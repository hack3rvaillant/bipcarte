require "test_helper"
require "tmpdir"

# Alerte de pic 5xx (COM-42) : compte les 5xx des logs Rails sur une fenêtre,
# seuils par env, cooldown anti-spam, alerte via AlertNotifier, aucune PII.
class Http5xxSpikeAlertJobTest < ActiveJob::TestCase
  include ActiveSupport::Testing::TimeHelpers

  ENV_KEYS = %w[
    OPS_RAILS_LOG_PATH OPS_5XX_WINDOW_MINUTES OPS_5XX_ALERT_COUNT OPS_5XX_ALERT_PERCENT
    OPS_5XX_MIN_REQUESTS OPS_5XX_COOLDOWN_MINUTES OPS_5XX_LOG_TAIL_BYTES
  ].freeze

  setup do
    @tmpdir = Dir.mktmpdir("bipcarte-5xx")
    @log_path = File.join(@tmpdir, "production.log")
    @previous_env = ENV_KEYS.to_h { |key| [ key, ENV[key] ] }
    ENV_KEYS.each { |key| ENV.delete(key) }
    ENV["OPS_RAILS_LOG_PATH"] = @log_path
    travel_to Time.utc(2026, 12, 15, 10, 0, 0)
  end

  teardown do
    travel_back
    FileUtils.remove_entry(@tmpdir) if @tmpdir && Dir.exist?(@tmpdir)
    @previous_env.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
  end

  def log_line(status, at: Time.current, request_id: "req-1")
    "I, [#{at.utc.iso8601(6)} #42] INFO -- : [#{request_id}] " \
      "Completed #{status} #{status == 200 ? 'OK' : 'Internal Server Error'} in 12ms"
  end

  def write_log(count_5xx: 0, count_200: 0, at: Time.current, request_id: "req-1")
    lines = []
    count_200.times { lines << log_line(200, at: at, request_id: request_id) }
    count_5xx.times { lines << log_line(500, at: at, request_id: request_id) }
    File.open(@log_path, "a") { |file| lines.each { |line| file.puts(line) } }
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
      Http5xxSpikeAlertJob.perform_now
    end
    calls
  end

  test "seuil non atteint : aucune alerte" do
    write_log(count_200: 100, count_5xx: 3)

    calls = run_job_with_recorder

    assert_empty calls
  end

  test "aucune erreur 5xx sur un volume élevé : aucune alerte" do
    write_log(count_200: 100, count_5xx: 0)

    calls = run_job_with_recorder

    assert_empty calls
  end

  test "lecture bornée aux derniers octets du journal (ligne partielle écartée)" do
    ENV["OPS_5XX_LOG_TAIL_BYTES"] = "4000"
    write_log(count_200: 30, count_5xx: 0, at: Time.current - 1.minute)
    write_log(count_200: 30, count_5xx: 25, at: Time.current)

    calls = run_job_with_recorder

    assert_equal 1, calls.size
    assert_includes calls.first[:body], "5xx=25"
  end

  test "journal illisible (permissions) : job non bloquant" do
    write_log(count_200: 100, count_5xx: 30)
    File.chmod(0o000, @log_path)

    assert_nothing_raised { Http5xxSpikeAlertJob.perform_now }
  ensure
    File.chmod(0o644, @log_path) if @log_path && File.exist?(@log_path)
  end

  test "5xx strictement au seuil (20) : aucune alerte" do
    write_log(count_200: 500, count_5xx: 20)

    calls = run_job_with_recorder

    assert_empty calls
  end

  test "seuil de volume dépassé (> 20 5xx) : alerte critique sans PII" do
    write_log(count_200: 500, count_5xx: 21, request_id: "req-table-token-secret")

    calls = run_job_with_recorder

    assert_equal 1, calls.size
    alert = calls.first
    assert_equal :critical, alert[:severity]
    assert_equal "http_5xx_spike", alert[:source]
    assert_includes alert[:title], "5xx"
    assert_includes alert[:body], "5xx=21"
    assert_includes alert[:body], "requêtes=521"
    refute_includes alert[:body], "table-token-secret"
    refute_includes alert[:body], "/r/"
  end

  test "seuil de pourcentage dépassé (> 5 %) sous le seuil de volume : alerte" do
    write_log(count_200: 94, count_5xx: 6)

    calls = run_job_with_recorder

    assert_equal 1, calls.size
    assert_includes calls.first[:body], "6.0 %"
  end

  test "pourcentage au seuil exact (5 %) : aucune alerte" do
    write_log(count_200: 95, count_5xx: 5)

    calls = run_job_with_recorder

    assert_empty calls
  end

  test "pourcentage élevé mais trop peu de requêtes : aucune alerte" do
    write_log(count_200: 1, count_5xx: 5)

    calls = run_job_with_recorder

    assert_empty calls
  end

  test "seuils configurables par variables d'environnement" do
    ENV["OPS_5XX_ALERT_COUNT"] = "2"
    write_log(count_200: 100, count_5xx: 3)

    calls = run_job_with_recorder

    assert_equal 1, calls.size
    assert_includes calls.first[:body], "5xx=3"
  end

  test "cooldown anti-spam : une seule alerte par fenêtre de cooldown" do
    write_log(count_200: 500, count_5xx: 30)

    first_run = run_job_with_recorder
    second_run = run_job_with_recorder

    assert_equal 1, first_run.size
    assert_empty second_run

    travel 31.minutes
    write_log(count_200: 500, count_5xx: 30, at: Time.current)
    third_run = run_job_with_recorder

    assert_equal 1, third_run.size
  end

  test "les 5xx antérieurs à la fenêtre ne déclenchent pas d'alerte" do
    write_log(count_200: 500, count_5xx: 30, at: Time.current - 10.minutes)
    write_log(count_200: 100, count_5xx: 1, at: Time.current)

    calls = run_job_with_recorder

    assert_empty calls
  end

  test "fichier de log absent : no-op sans erreur ni alerte" do
    FileUtils.rm_f(@log_path)

    calls = run_job_with_recorder

    assert_empty calls
  end

  test "un échec d'AlertNotifier ne casse pas le job" do
    write_log(count_200: 500, count_5xx: 30)

    assert_nothing_raised do
      with_alert_notifier(->(**_) { raise "canal down" }) do
        Http5xxSpikeAlertJob.perform_now
      end
    end
  end

  test "notify retourne false (cas réel) : pas de cooldown, ré-alerte au run suivant" do
    write_log(count_200: 500, count_5xx: 30)

    first_calls = []
    with_alert_notifier(->(**kwargs) { first_calls << kwargs; false }) do
      Http5xxSpikeAlertJob.perform_now
    end
    assert_equal 1, first_calls.size

    second_calls = run_job_with_recorder
    assert_equal 1, second_calls.size
  end
end
