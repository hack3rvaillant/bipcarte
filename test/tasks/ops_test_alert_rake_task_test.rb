require "test_helper"
require "rake"

class OpsTestAlertRakeTaskTest < ActiveSupport::TestCase
  setup do
    Rails.application.load_tasks unless Rake::Task.task_defined?("ops:test_alert")
    @saved_webhook = ENV["OPS_ALERT_WEBHOOK_URL"]
  end

  teardown do
    @saved_webhook.nil? ? ENV.delete("OPS_ALERT_WEBHOOK_URL") : ENV["OPS_ALERT_WEBHOOK_URL"] = @saved_webhook
  end

  def with_alert_notifier(handler)
    original = AlertNotifier.method(:notify)
    AlertNotifier.define_singleton_method(:notify) { |**kwargs| handler.call(**kwargs) }
    yield
  ensure
    AlertNotifier.define_singleton_method(:notify, original)
  end

  def run_task
    Rake::Task["ops:test_alert"].reenable
    capture_io { Rake::Task["ops:test_alert"].invoke }
  end

  test "ops:test_alert envoie une alerte de test via AlertNotifier sans afficher le secret" do
    ENV["OPS_ALERT_WEBHOOK_URL"] = "https://alerts.example.test/secret-token-12345"
    calls = []

    output, = with_alert_notifier(->(**kwargs) { calls << kwargs; true }) { run_task }

    assert_equal 1, calls.size
    assert_equal :warning, calls.first[:severity]
    assert_equal "ops:test_alert", calls.first[:source]
    assert_includes calls.first[:title], "Test alerte Bipcarte"
    assert_includes output, "[ops:test_alert] envoyee=oui"
    refute_includes output, "secret-token-12345"
  end

  test "ops:test_alert signale l'échec d'envoi sans lever" do
    output, = with_alert_notifier(->(**_) { false }) { run_task }

    assert_includes output, "[ops:test_alert] envoyee=non"
  end
end
