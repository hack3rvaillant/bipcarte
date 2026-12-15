require "test_helper"

# Contrôle quotidien de l'occupation disque (COM-42) : alerte si `/` ou le volume
# de sauvegardes dépasse le seuil (85 % par défaut), cooldown par montage, sonde
# stubée dans les tests.
class DiskSpaceAlertJobTest < ActiveJob::TestCase
  include ActiveSupport::Testing::TimeHelpers

  ENV_KEYS = %w[BACKUP_DIR OPS_DISK_WARN_PERCENT OPS_DISK_CRITICAL_PERCENT OPS_DISK_COOLDOWN_HOURS].freeze

  FakeProbe = Struct.new(:usages) do
    def usage(path)
      usages[path]
    end
  end

  setup do
    @previous_env = ENV_KEYS.to_h { |key| [ key, ENV[key] ] }
    ENV_KEYS.each { |key| ENV.delete(key) }
    @previous_factory = DiskSpaceAlertJob.probe_factory
    travel_to Time.utc(2026, 12, 15, 4, 0, 0)
    stub_usage("/" => 50)
  end

  teardown do
    travel_back
    DiskSpaceAlertJob.probe_factory = @previous_factory
    @previous_env.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
  end

  def stub_usage(usages)
    DiskSpaceAlertJob.probe_factory = -> { FakeProbe.new(usages) }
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
      DiskSpaceAlertJob.perform_now
    end
    calls
  end

  test "usage sous le seuil : aucune alerte" do
    stub_usage("/" => 84)

    assert_empty run_job_with_recorder
  end

  test "usage exactement au seuil (85 %) : aucune alerte" do
    stub_usage("/" => 85)

    assert_empty run_job_with_recorder
  end

  test "usage au-dessus de 85 % : alerte warning" do
    stub_usage("/" => 86)

    calls = run_job_with_recorder

    assert_equal 1, calls.size
    assert_equal :warning, calls.first[:severity]
    assert_equal "disk", calls.first[:source]
    assert_includes calls.first[:title], "/"
    assert_includes calls.first[:title], "86"
  end

  test "usage au-dessus du seuil critique (95 %) : alerte critical" do
    stub_usage("/" => 96)

    calls = run_job_with_recorder

    assert_equal :critical, calls.first[:severity]
  end

  test "le volume de sauvegardes (BACKUP_DIR) est contrôlé en plus de /" do
    ENV["BACKUP_DIR"] = "/rails/backups"
    stub_usage("/" => 40, "/rails/backups" => 90)

    calls = run_job_with_recorder

    assert_equal 1, calls.size
    assert_includes calls.first[:title], "/rails/backups"
  end

  test "seuil warning configurable par variable d'environnement" do
    ENV["OPS_DISK_WARN_PERCENT"] = "70"
    stub_usage("/" => 71)

    assert_equal 1, run_job_with_recorder.size
  end

  test "cooldown : une seule alerte par montage et par 24 h" do
    stub_usage("/" => 90)

    assert_equal 1, run_job_with_recorder.size
    assert_empty run_job_with_recorder

    travel 25.hours
    assert_equal 1, run_job_with_recorder.size
  end

  test "sonde muette (nil) : aucune alerte, aucune erreur" do
    stub_usage("/" => nil)

    assert_empty run_job_with_recorder
  end

  test "un échec d'AlertNotifier ne casse pas le job" do
    stub_usage("/" => 90)

    assert_nothing_raised do
      with_alert_notifier(->(**_) { raise "canal down" }) do
        DiskSpaceAlertJob.perform_now
      end
    end
  end

  test "notify retourne false (cas réel) : pas de cooldown, ré-alerte au run suivant" do
    stub_usage("/" => 96)

    first_calls = []
    with_alert_notifier(->(**kwargs) { first_calls << kwargs; false }) do
      DiskSpaceAlertJob.perform_now
    end
    assert_equal 1, first_calls.size
    assert_equal :critical, first_calls.first[:severity]

    second_calls = run_job_with_recorder
    assert_equal 1, second_calls.size
    assert_equal :critical, second_calls.first[:severity]
  end

  test "sonde en exception : job non bloquant" do
    DiskSpaceAlertJob.probe_factory = -> { raise "sonde cassée" }

    assert_nothing_raised { DiskSpaceAlertJob.perform_now }
  end

  # Sous-classe simulant un verrou déjà détenu par une autre exécution.
  class LockedDiskSpaceAlertJob < DiskSpaceAlertJob
    private
      def try_lock(_connection, _key)
        false
      end
  end

  test "verrou déjà détenu par une autre exécution : vérification ignorée" do
    stub_usage("/" => 90)
    calls = []

    with_alert_notifier(->(**kwargs) { calls << kwargs; true }) do
      LockedDiskSpaceAlertJob.perform_now
    end

    assert_empty calls
  end
end
