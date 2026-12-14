require "test_helper"
require "stringio"

# Canal d'alerte unique de Bipcarte (COM-38) : webhook sortant (healthchecks.io,
# Telegram, générique) ou email de secours. Jamais d'exception vers l'appelant,
# jamais l'URL/le token dans les logs, aucune PII.
class AlertNotifierTest < ActiveJob::TestCase
  FakeHttp = Class.new do
    attr_reader :captured_request, :ssl, :timeouts

    def initialize(response)
      @response = response
      @timeouts = {}
    end

    def use_ssl=(value)
      @ssl = value
    end

    def open_timeout=(value)
      @timeouts[:open] = value
    end

    def read_timeout=(value)
      @timeouts[:read] = value
    end

    def write_timeout=(value)
      @timeouts[:write] = value
    end

    def request(req)
      @captured_request = req
      @response
    end
  end

  setup do
    @log = StringIO.new
    @logger = Logger.new(@log)
    @saved_env = %w[OPS_ALERT_WEBHOOK_URL OPS_ALERT_EMAIL].to_h { |name| [ name, ENV[name] ] }
    ENV.delete("OPS_ALERT_WEBHOOK_URL")
    ENV.delete("OPS_ALERT_EMAIL")
    ActionMailer::Base.deliveries.clear
  end

  teardown do
    @saved_env.each { |name, value| value.nil? ? ENV.delete(name) : ENV[name] = value }
  end

  def http_ok
    Net::HTTPOK.new("1.1", "200", "OK")
  end

  def notify(**options)
    AlertNotifier.new(logger: @logger, **options)
  end

  test "envoi webhook OK : payload texte JSON, métadonnées non-PII, timeouts courts" do
    ENV["OPS_ALERT_WEBHOOK_URL"] = "https://alerts.example.test/hook"
    http = FakeHttp.new(http_ok)

    result = notify(http_factory: ->(_uri) { http })
      .notify(title: "Commande bloquée", body: "File cuisine saturée", severity: :critical, source: "kitchen")

    assert_equal true, result
    assert_equal true, http.ssl
    assert_equal "/hook", http.captured_request.path
    assert_equal "application/json", http.captured_request["Content-Type"]
    assert http.timeouts.values.all? { |value| value <= 5 }, "timeouts ≤ 5 s : #{http.timeouts.inspect}"

    payload = JSON.parse(http.captured_request.body)
    assert_equal [ "text" ], payload.keys
    text = payload["text"]
    assert_includes text, "[CRITICAL] Commande bloquée"
    assert_includes text, "File cuisine saturée"
    assert_includes text, "service=bipcarte"
    assert_includes text, "env=test"
    assert_includes text, "source=kitchen"
    assert_match(/time=\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z/, text)
    refute_match(/[\w.+-]+@[\w.-]+\.\w+/, text, "aucune PII (email) dans le payload")
    assert_includes @log.string, "envoyée (kitchen)"
    refute_includes @log.string, "alerts.example.test"
  end

  test "payload sans PII : le texte n'ajoute que titre, corps, service, env, source et horodatage" do
    ENV["OPS_ALERT_WEBHOOK_URL"] = "http://alerts.example.test:8080/hook"
    http = FakeHttp.new(http_ok)

    notify(http_factory: ->(_uri) { http })
      .notify(title: "Disque", body: "82 %", severity: :warning, source: "ops")

    text = JSON.parse(http.captured_request.body)["text"]
    assert_equal [
      "[WARNING] Disque",
      "82 %",
      "service=bipcarte env=test source=ops time=#{text[/time=(\S+)\z/, 1]}"
    ], text.lines.map(&:chomp)
    assert_equal %i[open read write].sort, http.timeouts.keys.sort
  end

  test "corps vide omis, sévérité inconnue ramenée à warning, source par défaut" do
    ENV["OPS_ALERT_WEBHOOK_URL"] = "https://alerts.example.test/hook"
    http = FakeHttp.new(http_ok)

    notify(http_factory: ->(_uri) { http })
      .notify(title: "  Ping  ", severity: :inconnue, source: "   ")

    text = JSON.parse(http.captured_request.body)["text"]
    lines = text.lines.map(&:chomp)
    assert_equal 2, lines.size
    assert_equal "[WARNING] Ping", lines[0]
    assert_includes lines[1], "source=app"
  end

  test "URL absente et aucun email ⇒ no-op silencieux, aucun HTTP" do
    called = false
    result = notify(transport: ->(*) { called = true })
      .notify(title: "Alerte", severity: :warning)

    assert_equal false, result
    assert_equal false, called
    assert_includes @log.string, "aucun canal d'alerte configuré"
  end

  test "URL absente + OPS_ALERT_EMAIL ⇒ envoi email de secours" do
    ENV["OPS_ALERT_EMAIL"] = "ops@example.test"

    result = AlertNotifier.new(logger: @logger)
      .notify(title: "Base indisponible", body: "Postgres ne répond plus", severity: :critical, source: "monitor")

    assert_equal true, result
    mail = ActionMailer::Base.deliveries.last
    assert_not_nil mail
    assert_equal [ "ops@example.test" ], mail.to
    assert_equal "[Bipcarte test] CRITICAL — Base indisponible", mail.subject
    assert_includes mail.body.to_s, "Postgres ne répond plus"
    assert_includes mail.body.to_s, "source=monitor"
    assert_includes @log.string, "envoyée par email (monitor)"
  end

  test "échec d'envoi email ⇒ retourne false sans lever" do
    ENV["OPS_ALERT_EMAIL"] = "ops@example.test"
    original = OpsAlertMailer.method(:alert)
    OpsAlertMailer.define_singleton_method(:alert) { |**| raise StandardError, "SMTP refusé" }

    result = AlertNotifier.new(logger: @logger).notify(title: "Alerte")

    assert_equal false, result
    assert_includes @log.string, "échec d'envoi de l'alerte par email (StandardError)"
  ensure
    OpsAlertMailer.define_singleton_method(:alert, original)
  end

  test "réponse HTTP non-2xx ⇒ false, code loggé, URL/secret jamais loggés" do
    ENV["OPS_ALERT_WEBHOOK_URL"] = "https://alerts.example.test/T0KEN-SECRET"
    http = FakeHttp.new(Net::HTTPInternalServerError.new("1.1", "500", "Internal Server Error"))

    result = notify(http_factory: ->(_uri) { http }).notify(title: "Alerte")

    assert_equal false, result
    assert_includes @log.string, "HTTP 500"
    refute_includes @log.string, "T0KEN-SECRET"
    refute_includes @log.string, "alerts.example.test"
  end

  test "timeout (read/open) ⇒ false, jamais d'exception" do
    ENV["OPS_ALERT_WEBHOOK_URL"] = "https://alerts.example.test/hook"

    [ Net::ReadTimeout.new, Net::OpenTimeout.new ].each do |error|
      result = notify(transport: ->(*) { raise error }).notify(title: "Alerte")
      assert_equal false, result
    end
    assert_includes @log.string, "délai dépassé"
  end

  test "erreur réseau ⇒ false, seule la classe d'erreur est loggée, pas l'URL" do
    ENV["OPS_ALERT_WEBHOOK_URL"] = "https://alerts.example.test/T0KEN-SECRET"

    result = notify(transport: ->(*) { raise Errno::ECONNREFUSED }).notify(title: "Alerte")

    assert_equal false, result
    assert_includes @log.string, "erreur réseau"
    assert_includes @log.string, "Errno::ECONNREFUSED"
    refute_includes @log.string, "T0KEN-SECRET"
  end

  test "URL invalide ou non-HTTP ⇒ false, loggée sans secret" do
    [ "pas une url", "ftp://alerts.example.test/hook", "http:///hook" ].each do |url|
      ENV["OPS_ALERT_WEBHOOK_URL"] = url
      result = notify(transport: ->(*) { flunk "aucun appel HTTP attendu pour #{url}" }).notify(title: "Alerte")
      assert_equal false, result
    end
    assert_includes @log.string, "OPS_ALERT_WEBHOOK_URL invalide"
  end

  test "transport réel (Net::HTTP fabriqué) : POST JSON avec les bons timeouts, http et https" do
    ENV["OPS_ALERT_WEBHOOK_URL"] = "http://alerts.example.test/hook"
    http = FakeHttp.new(http_ok)

    assert_equal true, notify(http_factory: ->(_uri) { http }).notify(title: "Alerte")
    assert_equal false, http.ssl
    assert_instance_of Net::HTTP::Post, http.captured_request
    assert_equal 3, http.timeouts[:open]
    assert_equal 5, http.timeouts[:read]
    assert_equal 5, http.timeouts[:write]
  end

  test "AlertNotifier.notify sans canal configuré ⇒ no-op via la méthode de classe" do
    assert_equal false, AlertNotifier.notify(title: "Alerte", severity: :info)
  end

  test "erreur inattendue ⇒ rescue global, retourne false sans lever" do
    exploding_title = Object.new
    exploding_title.define_singleton_method(:to_s) { raise "boum" }

    result = AlertNotifier.notify(title: exploding_title)

    assert_equal false, result
  end

  test "async: true enfile AlertDeliveryJob sans bloquer l'appelant" do
    ENV["OPS_ALERT_WEBHOOK_URL"] = "https://alerts.example.test/hook"

    assert_enqueued_with(job: AlertDeliveryJob, args: [ {
      title: "Alerte", body: "Détail", severity: "critical", source: "orders"
    } ]) do
      assert_equal true, AlertNotifier.notify(title: "Alerte", body: "Détail", severity: :critical,
                                              source: "orders", async: true)
    end
  end

  test "async: true avec file indisponible ⇒ false, aucune exception, ni URL ni token loggés" do
    ENV["OPS_ALERT_WEBHOOK_URL"] = "https://alerts.example.test/botT0KEN-SECRET/sendMessage"
    original = AlertDeliveryJob.method(:perform_later)
    AlertDeliveryJob.define_singleton_method(:perform_later) { |**| raise "queue down" }

    saved_logger = Rails.logger
    Rails.logger = @logger
    result = AlertNotifier.notify(title: "Alerte", body: "Détail", severity: :critical,
                                  source: "orders", async: true)

    assert_equal false, result
    assert_includes @log.string, "échec de mise en file de l'alerte (RuntimeError)"
    refute_includes @log.string, "T0KEN-SECRET"
    refute_includes @log.string, "alerts.example.test"
    refute_includes @log.string, "queue down"
  ensure
    Rails.logger = saved_logger if defined?(saved_logger) && saved_logger
    AlertDeliveryJob.define_singleton_method(:perform_later, original)
  end

  test "severity critical sans canal configuré ⇒ log warn explicite" do
    result = notify.notify(title: "Base indisponible", severity: :critical, source: "monitor")

    assert_equal false, result
    assert_includes @log.string, "WARN"
    assert_includes @log.string, "aucun canal d'alerte configuré"
    assert_includes @log.string, "critical"
  end
end
