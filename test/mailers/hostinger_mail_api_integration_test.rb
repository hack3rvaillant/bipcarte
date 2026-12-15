require "test_helper"

# Intégration ActionMailer → delivery method :hostinger_mail_api (COM-121),
# HTTP simulé (aucun réseau réel). Vérifie que DemoRequestMailer et
# OpsAlertMailer passent bien par la Hostinger Mail API quand le delivery
# method est sélectionné.
class HostingerMailApiIntegrationTest < ActionMailer::TestCase
  MAILBOX_ID = "ACcd2a971bc3b0d08380c3539869ec"
  API_KEY = "cle-secrete-integration-0123456789"

  class FakeHttp
    attr_reader :requests

    def initialize
      @requests = []
    end

    def use_ssl=(value); @ssl = value; end
    def open_timeout=(value); @open_timeout = value; end
    def read_timeout=(value); @read_timeout = value; end
    def write_timeout=(value); @write_timeout = value; end
    def write_timeout; @write_timeout; end

    def request(req)
      @requests << req
      Net::HTTPNoContent.new("1.1", "204", "No Content")
    end
  end

  setup do
    @fake_http = FakeHttp.new
    @saved_method = ActionMailer::Base.delivery_method
    @saved_settings = ActionMailer::Base.hostinger_mail_api_settings
    ActionMailer::Base.delivery_method = :hostinger_mail_api
    ActionMailer::Base.hostinger_mail_api_settings = {
      api_key: API_KEY,
      mailbox_id: MAILBOX_ID,
      base_url: "https://api.mail.example.test",
      http_factory: ->(_uri) { @fake_http }
    }
  end

  teardown do
    ActionMailer::Base.delivery_method = @saved_method
    ActionMailer::Base.hostinger_mail_api_settings = @saved_settings
  end

  test "DemoRequestMailer.notify est envoyé via la Hostinger Mail API" do
    demo_request = DemoRequest.create!(
      restaurant_name: "Kebab du Coin",
      city: "Bordeaux",
      contact: "contact@exemple.test",
      message: "15 tables",
      consent: true
    )

    email = DemoRequestMailer.notify(demo_request, to: "demo@bipcarte.fr")
    assert_nothing_raised { email.deliver_now }

    assert_equal 1, @fake_http.requests.size
    request = @fake_http.requests.first
    assert_equal "/api/v1/mailboxes/#{MAILBOX_ID}/send", request.path
    assert_equal "Bearer #{API_KEY}", request["Authorization"]

    payload = JSON.parse(request.body)
    assert_equal [ "demo@bipcarte.fr" ], payload["to"]
    assert_equal "Nouvelle demande de démo — Kebab du Coin", payload["subject"]
    assert_includes payload["text"], "Kebab du Coin"
    assert_not payload.key?("cc")
    assert_not payload.key?("bcc")
  end

  test "OpsAlertMailer.alert est envoyé via la Hostinger Mail API" do
    OpsAlertMailer.alert(to: "ops@bipcarte.fr", subject: "[Bipcarte] alerte", body: "Disque 82 %").deliver_now

    assert_equal 1, @fake_http.requests.size
    payload = JSON.parse(@fake_http.requests.first.body)
    assert_equal [ "ops@bipcarte.fr" ], payload["to"]
    assert_equal "[Bipcarte] alerte", payload["subject"]
    assert_equal "Disque 82 %", payload["text"]
  end

  # L'API envoie toujours depuis la boîte du token (demo@bipcarte.fr) ; le
  # `From` du mail ne sert que pour le nom affiché (displayName). Aucun champ
  # `from` n'est envoyé à l'API.
  test "OPS_ALERT_FROM défini : displayName vient du From, aucun champ from dans le payload" do
    saved = ENV["OPS_ALERT_FROM"]
    ENV["OPS_ALERT_FROM"] = "Alerte Bipcarte <alertes@bipcarte.fr>"

    OpsAlertMailer.alert(to: "ops@bipcarte.fr", subject: "Alerte", body: "Disque 82 %").deliver_now

    payload = JSON.parse(@fake_http.requests.first.body)
    assert_equal "Alerte Bipcarte", payload["displayName"]
    assert_not payload.key?("from"), "l'API envoie toujours depuis la boîte du token"
  ensure
    saved.nil? ? ENV.delete("OPS_ALERT_FROM") : ENV["OPS_ALERT_FROM"] = saved
  end
end
