require "test_helper"

class OpsAlertMailerTest < ActionMailer::TestCase
  test "construit l'email d'alerte ops sans PII supplémentaire" do
    mail = OpsAlertMailer.alert(
      to: "ops@example.test",
      subject: "[Bipcarte production] CRITICAL — Base indisponible",
      body: "service=bipcarte env=production"
    )

    assert_equal [ "ops@example.test" ], mail.to
    assert_equal [ "alertes@bipcarte.fr" ], mail.from
    assert_equal "[Bipcarte production] CRITICAL — Base indisponible", mail.subject
    assert_includes mail.body.to_s, "service=bipcarte env=production"
  end
end
