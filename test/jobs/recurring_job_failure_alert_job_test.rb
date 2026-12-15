require "test_helper"

# Alerte des jobs Solid Queue en échec (COM-42) : détecte les FailedExecution
# non encore traités, déduplique par job (cooldown 24 h) et par exécution,
# alerte via AlertNotifier sans PII (ni message d'erreur, ni arguments).
class RecurringJobFailureAlertJobTest < ActiveJob::TestCase
  include ActiveSupport::Testing::TimeHelpers

  ENV_KEYS = %w[OPS_RECURRING_JOB_COOLDOWN_HOURS].freeze

  setup do
    @previous_env = ENV_KEYS.to_h { |key| [ key, ENV[key] ] }
    ENV_KEYS.each { |key| ENV.delete(key) }
    travel_to Time.utc(2026, 12, 15, 10, 0, 0)
  end

  teardown do
    travel_back
    @previous_env.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
  end

  def create_failed_job(class_name: "PurgeExpiredOrdersJob", at: Time.current, message: "note client confidentielle")
    job = SolidQueue::Job.create!(
      queue_name: "default",
      class_name: class_name,
      arguments: [],
      created_at: at,
      updated_at: at
    )
    SolidQueue::FailedExecution.create!(
      job_id: job.id,
      error: { exception_class_name: "RuntimeError", message: message, backtrace: [] },
      created_at: at
    )
    job
  end

  def with_alert_notifier(handler)
    original = AlertNotifier.method(:notify)
    AlertNotifier.define_singleton_method(:notify) { |**kwargs| handler.call(**kwargs) }
    yield
  ensure
    AlertNotifier.define_singleton_method(:notify, original)
  end

  def run_job_with_recorder
    calls = []
    with_alert_notifier(->(**kwargs) { calls << kwargs; true }) do
      RecurringJobFailureAlertJob.perform_now
    end
    calls
  end

  test "aucune exécution en échec : aucune alerte" do
    assert_empty run_job_with_recorder
  end

  test "une exécution en échec : alerte critique sans message d'erreur ni PII" do
    create_failed_job

    calls = run_job_with_recorder

    assert_equal 1, calls.size
    alert = calls.first
    assert_equal :critical, alert[:severity]
    assert_equal "recurring_job_failure", alert[:source]
    assert_includes alert[:body], "job=PurgeExpiredOrdersJob"
    assert_includes alert[:body], "échecs=1"
    refute_includes alert[:body], "note client confidentielle"
  end

  test "la tâche récurrente associée est nommée dans l'alerte" do
    job = create_failed_job(class_name: "PurgeExpiredOrdersJob")
    SolidQueue::RecurringExecution.create!(
      job_id: job.id,
      task_key: "purge_expired_orders",
      run_at: Time.current,
      created_at: Time.current
    )

    calls = run_job_with_recorder

    assert_includes calls.first[:body], "tache=purge_expired_orders"
  end

  test "déduplication : une exécution déjà alertée n'est plus signalée" do
    create_failed_job

    assert_equal 1, run_job_with_recorder.size
    assert_empty run_job_with_recorder
  end

  test "cooldown par job : plusieurs échecs du même job en 24 h = une alerte" do
    create_failed_job
    create_failed_job(at: Time.current + 1.minute)

    assert_equal 1, run_job_with_recorder.size

    travel 2.hours
    create_failed_job(at: Time.current)
    assert_empty run_job_with_recorder

    travel 23.hours
    assert_equal 1, run_job_with_recorder.size
  end

  test "deux jobs différents en échec : deux alertes" do
    create_failed_job(class_name: "PurgeExpiredOrdersJob")
    create_failed_job(class_name: "BackupFreshnessCheckJob")

    calls = run_job_with_recorder

    assert_equal 2, calls.size
    assert_includes calls.map { |call| call[:body] }.join("\n"), "job=BackupFreshnessCheckJob"
  end

  test "un échec d'AlertNotifier ne casse pas le job et l'exécution reste à retraiter" do
    create_failed_job

    assert_nothing_raised do
      with_alert_notifier(->(**_) { raise "canal down" }) do
        RecurringJobFailureAlertJob.perform_now
      end
    end

    calls = run_job_with_recorder
    assert_equal 1, calls.size
  end

  test "notify retourne false (cas réel d'échec d'envoi) : exécution non marquée, réessayée au run suivant" do
    create_failed_job

    first_calls = []
    with_alert_notifier(->(**kwargs) { first_calls << kwargs; false }) do
      RecurringJobFailureAlertJob.perform_now
    end
    assert_equal 1, first_calls.size

    # Le cooldown n'a pas été posé et l'exécution n'est pas marquée : la passe
    # suivante réessaie l'alerte.
    second_calls = run_job_with_recorder
    assert_equal 1, second_calls.size
    assert_includes second_calls.first[:body], "job=PurgeExpiredOrdersJob"
  end

  test "un échec de notification ne bloque pas l'alerte des autres classes de job" do
    create_failed_job(class_name: "PurgeExpiredOrdersJob")
    create_failed_job(class_name: "BackupFreshnessCheckJob")

    sent_classes = []
    with_alert_notifier(->(**kwargs) {
      if kwargs[:body].include?("job=PurgeExpiredOrdersJob")
        false
      else
        sent_classes << kwargs[:body]
        true
      end
    }) do
      RecurringJobFailureAlertJob.perform_now
    end

    assert_equal 1, sent_classes.size
    retried = run_job_with_recorder
    assert_equal 1, retried.size
    assert_includes retried.first[:body], "job=PurgeExpiredOrdersJob"
  end

  test "les échecs de plus de 30 jours sont ignorés" do
    create_failed_job(at: 31.days.ago)

    assert_empty run_job_with_recorder
  end

  test "une exécution déjà traitée n'est pas re-signalée même après le cooldown" do
    create_failed_job
    assert_equal 1, run_job_with_recorder.size

    travel 25.hours
    assert_empty run_job_with_recorder
  end

  test "base Solid Queue indisponible : job non bloquant" do
    original = SolidQueue::FailedExecution.method(:includes)
    SolidQueue::FailedExecution.define_singleton_method(:includes) { |*| raise "base queue down" }

    assert_nothing_raised { RecurringJobFailureAlertJob.perform_now }
  ensure
    SolidQueue::FailedExecution.define_singleton_method(:includes, original)
  end
end
