# Alerte de pic d'erreurs 5xx (COM-42, runbook : docs/ops/alerting.md).
#
# Récurrent via config/recurring.yml (toutes les 5 min en production) : compte
# les requêtes terminées et les 5xx des logs Rails sur une fenêtre glissante
# (`OPS_RAILS_LOG_PATH`, défaut log/<env>.log) et alerte via AlertNotifier si :
# - 5xx > OPS_5XX_ALERT_COUNT (défaut 20), ou
# - total >= OPS_5XX_MIN_REQUESTS (défaut 20) et 5xx > OPS_5XX_ALERT_PERCENT %
#   (défaut 5 %).
# Cooldown anti-spam (`OPS_5XX_COOLDOWN_MINUTES`, défaut 30 min) via Rails.cache
# (Solid Cache en production), posé seulement si l'alerte est partie
# (`AlertNotifier.notify` retourne true). Aucune PII : seuls les compteurs et la
# fenêtre figurent dans l'alerte. Un échec d'AlertNotifier ne casse jamais le job.
class Http5xxSpikeAlertJob < ApplicationJob
  include Ops::AdvisoryLock
  include Ops::EnvConfig

  queue_as :default

  SOURCE_NAME = "http_5xx_spike"
  LOCK_KEY = 4_205_241_001
  DEFAULT_WINDOW_MINUTES = 5
  DEFAULT_ALERT_COUNT = 20
  DEFAULT_ALERT_PERCENT = 5.0
  DEFAULT_MIN_REQUESTS = 20
  DEFAULT_COOLDOWN_MINUTES = 30
  DEFAULT_TAIL_BYTES = 2_000_000
  COOLDOWN_CACHE_KEY = "ops:http_5xx_spike_alert:cooldown"

  def perform
    with_advisory_lock(LOCK_KEY) { check_for_spike }
  rescue StandardError => error
    Rails.logger.warn("Http5xxSpikeAlertJob: vérification interrompue (#{error.class.name})")
    nil
  end

  private
    def check_for_spike
      path = log_path
      unless File.file?(path)
        Rails.logger.info("Http5xxSpikeAlertJob: journal introuvable (#{path}), vérification ignorée (no-op)")
        return
      end

      result = parser.call(read_tail(path))
      return unless spike?(result)

      notify(result)
    end

    def parser
      Ops::Http5xxLogParser.new(window_minutes: integer_env("OPS_5XX_WINDOW_MINUTES", DEFAULT_WINDOW_MINUTES))
    end

    def spike?(result)
      return false if result.server_errors.zero?

      over_count = result.server_errors > integer_env("OPS_5XX_ALERT_COUNT", DEFAULT_ALERT_COUNT)
      over_percent = result.total_requests >= integer_env("OPS_5XX_MIN_REQUESTS", DEFAULT_MIN_REQUESTS) &&
        result.error_percent > float_env("OPS_5XX_ALERT_PERCENT", DEFAULT_ALERT_PERCENT)
      over_count || over_percent
    end

    def notify(result)
      return if Rails.cache.exist?(COOLDOWN_CACHE_KEY)

      sent = AlertNotifier.notify(
        title: "Bipcarte — pic d'erreurs 5xx",
        body: "5xx=#{result.server_errors} requêtes=#{result.total_requests} (#{result.error_percent} %) " \
              "fenêtre=#{integer_env('OPS_5XX_WINDOW_MINUTES', DEFAULT_WINDOW_MINUTES)} min",
        severity: :critical,
        source: SOURCE_NAME
      )
      return false unless sent

      cooldown_minutes = integer_env("OPS_5XX_COOLDOWN_MINUTES", DEFAULT_COOLDOWN_MINUTES)
      Rails.cache.write(COOLDOWN_CACHE_KEY, true, expires_in: cooldown_minutes.minutes)
      true
    rescue StandardError => error
      Rails.logger.error("Http5xxSpikeAlertJob: échec de l'alerte (#{error.class.name})")
      false
    end

    def log_path
      ENV["OPS_RAILS_LOG_PATH"].to_s.strip.presence || Rails.root.join("log", "#{Rails.env}.log").to_s
    end

    # Lit au plus les N derniers octets du journal (borne mémoire) et écarte la
    # première ligne si la lecture a commencé au milieu d'une ligne.
    def read_tail(path)
      max_bytes = integer_env("OPS_5XX_LOG_TAIL_BYTES", DEFAULT_TAIL_BYTES)
      File.open(path, "rb") do |file|
        start = [ file.size - max_bytes, 0 ].max
        file.seek(start)
        content = file.read.to_s
        content = content.split("\n", 2).last.to_s if start.positive?
        content.lines
      end
    end
end
