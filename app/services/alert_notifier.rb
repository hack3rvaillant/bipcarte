require "net/http"
require "uri"
require "json"

# Canal d'alerte unique de Bipcarte (runbook : docs/ops/uptime.md).
#
# Envoie une alerte texte vers le canal configuré par variables d'environnement,
# sans secret commité :
#   1. OPS_ALERT_WEBHOOK_URL (healthchecks.io, Telegram Bot API, webhook générique) :
#      POST JSON simple { "text": "..." } ;
#   2. sinon OPS_ALERT_EMAIL (SMTP configuré par SMTP_ADDRESS / SMTP_USERNAME /
#      SMTP_PASSWORD / SMTP_PORT, voir config/environments/production.rb).
#
# Garanties :
# - timeout HTTP court (≤ 5 s) et aucune exception ne remonte à l'appelant ;
# - aucun secret (URL, token, mot de passe) n'est loggé ; aucune PII n'est ajoutée ;
# - sans canal configuré : no-op silencieux (log info, retour false) ;
# - appel synchrone borné à 5 s ; `async: true` enfile AlertDeliveryJob (Solid Queue)
#   pour ne pas retarder une requête appelante.
class AlertNotifier
  SERVICE_NAME = "bipcarte"
  DEFAULT_SOURCE = "app"
  DEFAULT_SEVERITY = "warning"
  SEVERITIES = %w[info warning critical].freeze

  OPEN_TIMEOUT = 3
  READ_TIMEOUT = 5
  WRITE_TIMEOUT = 5

  class << self
    def notify(title:, body: "", severity: :warning, source: DEFAULT_SOURCE, async: false)
      if async
        enqueue_alert(title: title, body: body, severity: severity, source: source)
      else
        new.notify(title: title, body: body, severity: severity, source: source)
      end
    end

    private
      # Mettre l'alerte en file ne doit jamais lever vers l'appelant (file Solid
      # Queue indisponible, base saturée, etc.) : seule la classe d'erreur est loggée.
      def enqueue_alert(title:, body:, severity:, source:)
        AlertDeliveryJob.perform_later(title: title, body: body, severity: severity.to_s, source: source.to_s)
        true
      rescue StandardError => error
        Rails.logger.warn("AlertNotifier: échec de mise en file de l'alerte (#{error.class.name})")
        false
      end
  end

  def initialize(transport: nil, http_factory: nil, logger: nil)
    @transport = transport || method(:http_post)
    @http_factory = http_factory || ->(uri) { Net::HTTP.new(uri.host, uri.port) }
    @logger = logger || Rails.logger
  end

  def notify(title:, body: "", severity: :warning, source: DEFAULT_SOURCE)
    @title = title.to_s.strip
    @body = body.to_s
    @severity = normalize_severity(severity)
    @source = source.to_s.strip.presence || DEFAULT_SOURCE

    webhook_url = ENV["OPS_ALERT_WEBHOOK_URL"].to_s.strip
    if webhook_url.present?
      deliver_webhook(webhook_url)
    elsif ENV["OPS_ALERT_EMAIL"].to_s.strip.present?
      deliver_email
    else
      if @severity == "critical"
        @logger.warn("AlertNotifier: aucun canal d'alerte configuré, alerte critical non envoyée (#{@source})")
      else
        @logger.info("AlertNotifier: aucun canal d'alerte configuré, alerte #{@severity} ignorée (#{@source})")
      end
      false
    end
  rescue StandardError => error
    @logger.warn("AlertNotifier: échec d'envoi de l'alerte (#{error.class.name})")
    false
  end

  private
    def normalize_severity(severity)
      value = severity.to_s.strip.downcase
      SEVERITIES.include?(value) ? value : DEFAULT_SEVERITY
    end

    def metadata_line
      "service=#{SERVICE_NAME} env=#{Rails.env} source=#{@source} time=#{Time.now.utc.iso8601}"
    end

    def payload_text
      lines = [ "[#{@severity.upcase}] #{@title}" ]
      lines << @body unless @body.empty?
      lines << metadata_line
      lines.join("\n")
    end

    def payload_json
      { text: payload_text }.to_json
    end

    def deliver_webhook(url)
      uri = parse_uri(url)
      unless uri
        @logger.warn("AlertNotifier: OPS_ALERT_WEBHOOK_URL invalide, alerte #{@severity} non envoyée (#{@source})")
        return false
      end

      response = @transport.call(uri, payload_json, { "Content-Type" => "application/json" })
      if response.is_a?(Net::HTTPSuccess)
        @logger.info("AlertNotifier: alerte #{@severity} envoyée (#{@source})")
        true
      else
        @logger.warn("AlertNotifier: webhook a répondu HTTP #{response.code}, alerte #{@severity} non délivrée")
        false
      end
    rescue Net::OpenTimeout, Net::ReadTimeout, Timeout::Error => error
      @logger.warn("AlertNotifier: délai dépassé à l'envoi de l'alerte (#{error.class.name})")
      false
    rescue StandardError => error
      @logger.warn("AlertNotifier: erreur réseau à l'envoi de l'alerte (#{error.class.name})")
      false
    end

    def deliver_email
      OpsAlertMailer.alert(
        to: ENV["OPS_ALERT_EMAIL"].to_s.strip,
        subject: "[Bipcarte #{Rails.env}] #{@severity.upcase} — #{@title}",
        body: payload_text
      ).deliver_now
      @logger.info("AlertNotifier: alerte #{@severity} envoyée par email (#{@source})")
      true
    rescue StandardError => error
      @logger.warn("AlertNotifier: échec d'envoi de l'alerte par email (#{error.class.name})")
      false
    end

    def parse_uri(url)
      uri = URI.parse(url)
      uri if uri.is_a?(URI::HTTP) && uri.host.present?
    rescue URI::InvalidURIError
      nil
    end

    def http_post(uri, body, headers)
      http = @http_factory.call(uri)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = OPEN_TIMEOUT
      http.read_timeout = READ_TIMEOUT
      http.write_timeout = WRITE_TIMEOUT
      request = Net::HTTP::Post.new(uri.request_uri, headers)
      request.body = body
      http.request(request)
    end
end
