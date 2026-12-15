require "net/http"
require "json"
require "uri"

# Delivery method ActionMailer `hostinger_mail_api` (COM-121) : envoi
# applicatif via la Hostinger Mail API (boîte demo@bipcarte.fr), à la place du
# SMTP. Doc API : https://docs.hostinger.com/emails/mail-api.md
#
#   1. enregistré par config/initializers/hostinger_mail_api.rb ;
#   2. sélectionné dans config/environments/production.rb quand
#      HOSTINGER_EMAIL_API_KEY ET HOSTINGER_EMAIL_MAILBOX_ID sont présents
#      (SMTP_ADDRESS en repli) ;
#   3. la clé et la boîte viennent de l'ENV ou des settings ActionMailer
#      (`config.action_mailer.hostinger_mail_api_settings`), jamais du dépôt.
#
# Garanties :
# - un seul POST borné (timeouts ≤ 5 s), aucun retry bloquant dans le cycle
#   requête ; 2xx (204 attendu) = succès ;
# - non-2xx → DeliveryError avec status HTTP + code API seulement (jamais le
#   body brut) ; 429 → RateLimitedError mentionnant Retry-After ;
# - la clé API, l'en-tête Authorization et le body d'erreur ne sont jamais
#   loggés ni inclus dans les messages d'exception.
class HostingerMailApiDelivery
  DEFAULT_BASE_URL = "https://api.mail.hostinger.com".freeze
  DEFAULT_DISPLAY_NAME = "Bipcarte".freeze

  OPEN_TIMEOUT = 5
  READ_TIMEOUT = 5
  WRITE_TIMEOUT = 5

  class DeliveryError < StandardError; end
  class RateLimitedError < DeliveryError; end

  attr_reader :settings

  def initialize(settings = {})
    @settings = (settings || {}).to_h.transform_keys(&:to_sym)
  end

  def deliver!(mail)
    response = post_json(payload_for(mail))
    handle_response(response)
  end

  private
    def api_key
      setting(:api_key) || ENV["HOSTINGER_EMAIL_API_KEY"].to_s.strip
    end

    def mailbox_id
      setting(:mailbox_id) || ENV["HOSTINGER_EMAIL_MAILBOX_ID"].to_s.strip
    end

    def base_url
      value = setting(:base_url).to_s.strip
      value.presence || DEFAULT_BASE_URL
    end

    def setting(name)
      value = @settings[name]
      value.present? ? value : nil
    end

    def endpoint_uri
      encoded_mailbox = URI.encode_uri_component(mailbox_id.to_s)
      root = base_url.to_s.delete_suffix("/")
      URI.parse("#{root}/api/v1/mailboxes/#{encoded_mailbox}/send")
    end

    def payload_for(mail)
      to = Array(mail.to).compact
      raise DeliveryError, "Hostinger Mail API : destinataire manquant" if to.empty?

      payload = { to: to }
      cc = Array(mail.cc).compact
      bcc = Array(mail.bcc).compact
      payload[:cc] = cc if cc.any?
      payload[:bcc] = bcc if bcc.any?
      payload[:displayName] = display_name_for(mail)
      payload[:subject] = mail.subject.to_s
      text, html = bodies_for(mail)
      payload[:text] = text if text.present?
      payload[:html] = html if html.present?
      payload
    end

    def display_name_for(mail)
      name = mail[:from]&.display_names&.first.to_s.strip
      name.presence || DEFAULT_DISPLAY_NAME
    end

    # Part texte : le text_part s'il existe, sinon le corps décodé quand le
    # message n'a pas de part HTML. Part HTML décodée si présente.
    def bodies_for(mail)
      html_part = mail.html_part
      if mail.multipart?
        text = mail.text_part&.decoded
        [ text, html_part&.decoded ]
      elsif html_part
        [ nil, html_part.decoded ]
      elsif mail.mime_type.to_s == "text/html"
        [ nil, mail.body.decoded ]
      else
        [ mail.body.decoded, nil ]
      end
    end

    def post_json(payload)
      raise DeliveryError, "Hostinger Mail API : configuration incomplète (clé API ou boîte manquante)" if api_key.blank? || mailbox_id.blank?

      uri = endpoint_uri
      http = build_http(uri)
      request = Net::HTTP::Post.new(uri.request_uri, {
        "Authorization" => "Bearer #{api_key}",
        "Content-Type" => "application/json",
        "Accept" => "application/json"
      })
      request.body = payload.to_json
      http.request(request)
    rescue Net::OpenTimeout, Net::ReadTimeout, Timeout::Error
      raise DeliveryError, "Hostinger Mail API : délai dépassé (timeouts #{OPEN_TIMEOUT} s / #{READ_TIMEOUT} s)"
    rescue SocketError, SystemCallError, IOError, OpenSSL::SSL::SSLError, EOFError => error
      raise DeliveryError, "Hostinger Mail API : erreur réseau (#{error.class.name})"
    end

    def build_http(uri)
      http = http_factory.call(uri)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = OPEN_TIMEOUT
      http.read_timeout = READ_TIMEOUT
      http.write_timeout = WRITE_TIMEOUT
      http
    end

    def http_factory
      setting(:http_factory) || ->(uri) { Net::HTTP.new(uri.host, uri.port) }
    end

    def handle_response(response)
      return true if response.is_a?(Net::HTTPSuccess)

      status = response.code.to_i
      code = api_error_code(response)
      suffix = code ? " (#{code})" : ""

      if status == 429
        raise RateLimitedError, "Hostinger Mail API : HTTP 429#{suffix} — limite atteinte, réessayer après le délai Retry-After#{retry_after_suffix(response)}, sans retry bloquant"
      end

      raise DeliveryError, "Hostinger Mail API : HTTP #{status}#{suffix}"
    end

    # Seul le champ `code` du JSON d'erreur est extrait ; `error` et le body
    # brut ne sont jamais recopiés dans le message (pas de fuite de secret).
    def api_error_code(response)
      body = response.body.to_s
      return nil if body.empty?

      parsed = JSON.parse(body)
      code = parsed.is_a?(Hash) ? parsed["code"].to_s.strip : ""
      code.presence
    rescue JSON::ParserError
      nil
    end

    def retry_after_suffix(response)
      value = response["Retry-After"].to_s.strip[0, 32]
      value.present? ? " (#{value} s)" : ""
    end
end
