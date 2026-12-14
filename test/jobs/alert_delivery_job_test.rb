require "test_helper"

class AlertDeliveryJobTest < ActiveJob::TestCase
  test "perform relaie titre, corps, sévérité et source vers AlertNotifier" do
    captured = nil
    original = AlertNotifier.method(:notify)
    AlertNotifier.define_singleton_method(:notify) { |**kwargs| captured = kwargs; true }

    AlertDeliveryJob.perform_now(title: "Disque", body: "82 %", severity: "critical", source: "cron")

    assert_equal({ title: "Disque", body: "82 %", severity: "critical", source: "cron" }, captured)
  ensure
    AlertNotifier.define_singleton_method(:notify, original)
  end
end
