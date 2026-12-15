require "test_helper"

class DemoRequestMailerTest < ActionMailer::TestCase
  test "notify envoie la demande à l'adresse indiquée" do
    demo_request = DemoRequest.create!(
      restaurant_name: "Kebab du Coin",
      city: "Saint-Médard-en-Jalles",
      contact: "06 12 34 56 78",
      message: "15 tables",
      consent: true
    )

    email = DemoRequestMailer.notify(demo_request, to: "demo@bipcarte.fr")

    assert_emails 1 do
      email.deliver_now
    end
    assert_equal [ "demo@bipcarte.fr" ], email.to
    assert_equal [ "no-reply@bipcarte.fr" ], email.from
    assert_equal "Nouvelle demande de démo — Kebab du Coin", email.subject

    body = email.body.to_s
    assert_includes body, "Kebab du Coin"
    assert_includes body, "Saint-Médard-en-Jalles"
    assert_includes body, "06 12 34 56 78"
    assert_includes body, "15 tables"
    assert_includes body, "##{demo_request.id}"
    assert_no_match(/staging/i, body)
  end

  test "notify affiche un tiret quand le message est vide" do
    demo_request = DemoRequest.create!(
      restaurant_name: "Pizza du Parc",
      city: "Bordeaux",
      contact: "contact@monresto.fr",
      message: nil,
      consent: true
    )

    email = DemoRequestMailer.notify(demo_request, to: "demo@bipcarte.fr")
    assert_includes email.body.to_s, "—"
  end

  test "en staging, le destinataire est figé sur demo@bipcarte.fr quel que soit le to: demandé" do
    with_env("STAGING_PROTECTED" => "true", "DEMO_NOTIFICATION_EMAIL" => "autre@example.com") do
      email = build_mail(to: "autre@example.com")

      assert_equal [ "demo@bipcarte.fr" ], email.to
      assert_equal "demo@bipcarte.fr", DemoRequestMailer.delivery_recipient("autre@example.com")
    end
  end

  test "en staging, le sujet est préfixé [STAGING] " do
    with_env("STAGING_PROTECTED" => "true") do
      email = build_mail(to: "demo@bipcarte.fr")

      assert_equal "[STAGING] Nouvelle demande de démo — Kebab du Coin", email.subject
    end
  end

  test "hors staging (STAGING_PROTECTED absent ou false), destinataire et sujet sont inchangés" do
    [ nil, "false" ].each do |flag|
      with_env("STAGING_PROTECTED" => flag, "DEMO_NOTIFICATION_EMAIL" => "demo@bipcarte.fr") do
        email = build_mail(to: "demo@bipcarte.fr")

        assert_equal [ "demo@bipcarte.fr" ], email.to
        assert_equal "Nouvelle demande de démo — Kebab du Coin", email.subject
      end
    end
  end

  private
    def build_mail(to:)
      demo_request = DemoRequest.create!(
        restaurant_name: "Kebab du Coin",
        city: "Saint-Médard-en-Jalles",
        contact: "06 12 34 56 78",
        message: "15 tables",
        consent: true
      )
      DemoRequestMailer.notify(demo_request, to: to)
    end

    def with_env(vars)
      previous = ENV.to_h.slice(*vars.keys)
      vars.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
      yield
    ensure
      vars.each_key { |key| previous.key?(key) ? ENV[key] = previous[key] : ENV.delete(key) }
    end
end
