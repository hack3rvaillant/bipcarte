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

  test "OPS_ALERT_FROM personnalisé, sinon valeur vide retombe sur le défaut" do
    saved = ENV["OPS_ALERT_FROM"]
    ENV["OPS_ALERT_FROM"] = "ops@example.test"
    assert_equal [ "ops@example.test" ], OpsAlertMailer.alert(to: "ops@example.test", subject: "S", body: "B").from

    ENV["OPS_ALERT_FROM"] = "   "
    assert_equal [ "alertes@bipcarte.fr" ], OpsAlertMailer.alert(to: "ops@example.test", subject: "S", body: "B").from
  ensure
    saved.nil? ? ENV.delete("OPS_ALERT_FROM") : ENV["OPS_ALERT_FROM"] = saved
  end
end
