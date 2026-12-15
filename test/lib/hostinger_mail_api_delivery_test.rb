require "test_helper"
require "mail"

# Delivery method ActionMailer `hostinger_mail_api` (COM-121) : envoi applicatif
# via la Hostinger Mail API à la place du SMTP. HTTP entièrement simulé
# (aucun réseau réel), clé API jamais dans les messages d'erreur ni les logs.
class HostingerMailApiDeliveryTest < ActiveSupport::TestCase
  API_KEY = "cle-secrete-de-test-0123456789"
  MAILBOX_ID = "ACcd2a971bc3b0d08380c3539869ec"
  BASE_URL = "https://api.mail.example.test"

  class FakeHttp
    attr_reader :captured_request, :ssl, :timeouts, :uri, :calls

    def initialize(response)
      @response = response
      @timeouts = {}
      @calls = 0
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
      @calls += 1
      @captured_request = req
      @response
    end
  end

  def build_mail(from: "Bipcarte <demo@bipcarte.fr>", to: "client@example.test", subject: "Sujet de test", body: "Corps texte")
    Mail.new do
      from from
      self.to to
      subject subject
      body body
    end
  end

  def delivery(http, settings = {})
    HostingerMailApiDelivery.new({
      api_key: API_KEY,
      mailbox_id: MAILBOX_ID,
      base_url: BASE_URL,
      http_factory: ->(_uri) { http }
    }.merge(settings))
  end

  def http_response(klass, code, message, body: nil, headers: {})
    response = klass.new("1.1", code, message)
    response["Retry-After"] = headers["Retry-After"] if headers["Retry-After"]
    if body
      response.instance_variable_set(:@read, true)
      response.instance_variable_set(:@body, body)
    end
    response
  end

  test "succès 204 : POST JSON vers la boîte, Bearer, timeouts courts, payload complet" do
    http = FakeHttp.new(http_response(Net::HTTPNoContent, "204", "No Content"))
    mail = Mail.new do
      from "Bipcarte <demo@bipcarte.fr>"
      to "client@example.test"
      cc "copie@example.test"
      bcc "cache@example.test"
      subject "Votre demande de démo"
      text_part { body "Version texte" }
      html_part do
        content_type "text/html; charset=UTF-8"
        body "<p>Version HTML</p>"
      end
    end

    assert_equal true, delivery(http).deliver!(mail)

    assert_equal true, http.ssl
    assert_equal "/api/v1/mailboxes/#{MAILBOX_ID}/send", http.captured_request.path
    assert_equal "Bearer #{API_KEY}", http.captured_request["Authorization"]
    assert_equal "application/json", http.captured_request["Content-Type"]
    assert_equal 5, http.timeouts[:open]
    assert_equal 5, http.timeouts[:read]
    assert_equal 5, http.timeouts[:write]
    assert_equal 1, http.calls

    payload = JSON.parse(http.captured_request.body)
    assert_equal [ "client@example.test" ], payload["to"]
    assert_equal [ "copie@example.test" ], payload["cc"]
    assert_equal [ "cache@example.test" ], payload["bcc"]
    assert_equal "Bipcarte", payload["displayName"]
    assert_equal "Votre demande de démo", payload["subject"]
    assert_equal "Version texte", payload["text"]
    assert_equal "<p>Version HTML</p>", payload["html"]
  end

  test "payload : cc/bcc omis si vides, texte seul pour un corps simple, displayName sans nom = Bipcarte" do
    http = FakeHttp.new(http_response(Net::HTTPNoContent, "204", "No Content"))
    mail = build_mail(from: "demo@bipcarte.fr", to: [ "a@example.test", "b@example.test" ])

    assert_equal true, delivery(http).deliver!(mail)

    payload = JSON.parse(http.captured_request.body)
    assert_equal [ "a@example.test", "b@example.test" ], payload["to"]
    assert_not payload.key?("cc"), "cc doit être omis quand vide"
    assert_not payload.key?("bcc"), "bcc doit être omis quand vide"
    assert_not payload.key?("html"), "html doit être omis quand absent"
    assert_equal "Corps texte", payload["text"]
    assert_equal "Bipcarte", payload["displayName"]
  end

  test "settings par défaut : clé et boîte lues dans l'ENV, base URL Hostinger par défaut" do
    with_env("HOSTINGER_EMAIL_API_KEY" => "env-key", "HOSTINGER_EMAIL_MAILBOX_ID" => "ENVBOITE") do
      http = FakeHttp.new(http_response(Net::HTTPNoContent, "204", "No Content"))
      detail = HostingerMailApiDelivery.new(http_factory: ->(_uri) { http })
      uri = detail.send(:endpoint_uri)

      assert_equal "https://api.mail.hostinger.com", "#{uri.scheme}://#{uri.host}"
      assert_equal "/api/v1/mailboxes/ENVBOITE/send", uri.path

      assert_equal true, detail.deliver!(build_mail)
      assert_equal "Bearer env-key", http.captured_request["Authorization"]
    end
  end

  test "settings incomplets : erreur claire sans secret, aucun appel HTTP" do
    http = FakeHttp.new(http_response(Net::HTTPNoContent, "204", "No Content"))
    error = assert_raises(HostingerMailApiDelivery::DeliveryError) do
      delivery(http, api_key: "", mailbox_id: "").deliver!(build_mail)
    end

    assert_match(/configuration incomplète/i, error.message)
    assert_nil http.captured_request
  end

  test "erreur 401 : lève une DeliveryError avec status et code API, sans la clé ni le body brut" do
    http = FakeHttp.new(http_response(Net::HTTPUnauthorized, "401", "Unauthorized",
      body: '{"error":"Token invalide pour cle-secrete-de-test-0123456789","code":"ERR_UNAUTHORIZED"}'))

    error = assert_raises(HostingerMailApiDelivery::DeliveryError) do
      delivery(http).deliver!(build_mail)
    end

    assert_match(/HTTP 401/, error.message)
    assert_match(/ERR_UNAUTHORIZED/, error.message)
    assert_not_includes error.message, API_KEY
    assert_not_includes error.message, "Token invalide"
    assert_not_includes error.message, "Authorization"
  end

  test "erreur 422 : lève une DeliveryError avec le code API" do
    http = FakeHttp.new(http_response(Net::HTTPUnprocessableEntity, "422", "Unprocessable Entity",
      body: '{"error":"Requête invalide","code":"ERR_INVALID_PAYLOAD"}'))

    error = assert_raises(HostingerMailApiDelivery::DeliveryError) do
      delivery(http).deliver!(build_mail)
    end

    assert_match(/HTTP 422/, error.message)
    assert_match(/ERR_INVALID_PAYLOAD/, error.message)
  end

  test "429 : erreur claire mentionnant Retry-After, un seul appel HTTP sans retry" do
    http = FakeHttp.new(http_response(Net::HTTPTooManyRequests, "429", "Too Many Requests",
      body: '{"code":"ERR_RATE_LIMITED"}', headers: { "Retry-After" => "7" }))

    error = assert_raises(HostingerMailApiDelivery::RateLimitedError) do
      delivery(http).deliver!(build_mail)
    end

    assert_match(/HTTP 429/, error.message)
    assert_match(/ERR_RATE_LIMITED/, error.message)
    assert_match(/Retry-After/, error.message)
    assert_match(/7/, error.message)
    assert_equal 1, http.calls, "aucun retry ne doit être tenté sur 429"
  end

  test "429 : Retry-After recopié est borné à 32 caractères" do
    long_value = "9" * 80
    http = FakeHttp.new(http_response(Net::HTTPTooManyRequests, "429", "Too Many Requests",
      body: '{"code":"ERR_RATE_LIMITED"}', headers: { "Retry-After" => long_value }))

    error = assert_raises(HostingerMailApiDelivery::RateLimitedError) do
      delivery(http).deliver!(build_mail)
    end

    assert_includes error.message, long_value[0, 32]
    assert_not_includes error.message, long_value
  end

  test "destinataire manquant : DeliveryError claire, aucun appel HTTP" do
    http = FakeHttp.new(http_response(Net::HTTPNoContent, "204", "No Content"))
    mail = Mail.new do
      from "demo@bipcarte.fr"
      subject "Sujet sans destinataire"
      body "Corps"
    end

    error = assert_raises(HostingerMailApiDelivery::DeliveryError) do
      delivery(http).send(:payload_for, mail)
    end

    assert_match(/destinataire manquant/i, error.message)
    assert_equal 0, http.calls
    assert_nil http.captured_request
  end

  test "réponse non JSON : pas de body brut dans l'erreur" do
    http = FakeHttp.new(http_response(Net::HTTPBadGateway, "502", "Bad Gateway", body: "<html>bad gateway</html>"))

    error = assert_raises(HostingerMailApiDelivery::DeliveryError) do
      delivery(http).deliver!(build_mail)
    end

    assert_match(/HTTP 502/, error.message)
    assert_not_includes error.message, "bad gateway"
  end

  test "timeout réseau : converti en DeliveryError sans secret" do
    timeout_http = Class.new do
      def use_ssl=(_); end
      def open_timeout=(_); end
      def read_timeout=(_); end
      def write_timeout=(_); end
      def request(_req) = raise(Net::ReadTimeout, "execution expired")
    end.new

    error = assert_raises(HostingerMailApiDelivery::DeliveryError) do
      delivery(timeout_http, http_factory: ->(_uri) { timeout_http }).deliver!(build_mail)
    end

    assert_match(/délai dépassé/i, error.message)
    assert_not_includes error.message, API_KEY
  end

  test "enregistrement ActionMailer : :hostinger_mail_api pointe sur la classe" do
    assert_equal HostingerMailApiDelivery, ActionMailer::Base.delivery_methods[:hostinger_mail_api]
  end

  private
    def with_env(vars)
      saved = vars.keys.to_h { |name| [ name, ENV[name] ] }
      vars.each { |name, value| value.nil? ? ENV.delete(name) : ENV[name] = value }
      yield
    ensure
      saved.each { |name, value| value.nil? ? ENV.delete(name) : ENV[name] = value }
    end
end
