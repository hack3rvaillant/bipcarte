require "test_helper"
require "tmpdir"
require "digest"

class BackupFreshnessCheckJobTest < ActiveJob::TestCase
  include ActiveSupport::Testing::TimeHelpers

  setup do
    @backup_dir = Dir.mktmpdir("bipcarte-backups")
    @previous_env = ENV.to_h.slice("BACKUP_DIR", "BACKUP_ENV", "BACKUP_MAX_AGE_HOURS", "BACKUP_MIN_BYTES")
    ENV["BACKUP_DIR"] = @backup_dir
    ENV["BACKUP_ENV"] = "production"
    ENV.delete("BACKUP_MAX_AGE_HOURS")
    ENV.delete("BACKUP_MIN_BYTES")
    @alerts = []
  end

  teardown do
    FileUtils.remove_entry(@backup_dir) if @backup_dir && Dir.exist?(@backup_dir)
    %w[BACKUP_DIR BACKUP_ENV BACKUP_MAX_AGE_HOURS BACKUP_MIN_BYTES].each do |key|
      if @previous_env.key?(key)
        ENV[key] = @previous_env[key]
      else
        ENV.delete(key)
      end
    end
  end

  def daily_dir
    File.join(@backup_dir, "production", "daily")
  end

  def create_backup(name: "bipcarte_production-20261214-023000.sql.gz.enc", size: 2048, age_hours: 1, checksum: true, content: nil)
    FileUtils.mkdir_p(daily_dir)
    path = File.join(daily_dir, name)
    File.write(path, content || ("x" * size))
    mtime = (Time.current - (age_hours * 3600)).to_time
    File.utime(mtime, mtime, path)
    if checksum
      digest = Digest::SHA256.file(path).hexdigest
      File.write("#{path}.sha256", "#{digest}  #{File.basename(path)}\n")
    end
    path
  end

  def with_alert_notifier(handler)
    # Même convention que OrderBroadcastJobTest#with_stub (minitest 6 n'expose
    # plus Object#stub) : la méthode d'origine est restaurée dans ensure.
    original = AlertNotifier.method(:notify)
    AlertNotifier.define_singleton_method(:notify) do |**kwargs|
      handler.call(**kwargs)
    end
    yield
  ensure
    AlertNotifier.define_singleton_method(:notify, original)
  end

  def run_job_with_recorder
    calls = []
    with_alert_notifier(->(**kwargs) { calls << kwargs; true }) do
      BackupFreshnessCheckJob.perform_now
    end
    calls
  end

  test "backup récent valide < 24 h ⇒ aucune alerte" do
    create_backup(age_hours: 2)

    calls = run_job_with_recorder

    assert_empty calls
  end

  test "backup vieux de plus de 24 h ⇒ alerte critique" do
    create_backup(age_hours: 25)

    calls = run_job_with_recorder

    assert_equal 1, calls.size
    assert_equal :critical, calls.first[:severity]
    assert_equal "backup", calls.first[:source]
    assert_includes calls.first[:title], "trop ancienne"
  end

  test "backup absent ⇒ alerte" do
    FileUtils.mkdir_p(daily_dir)

    calls = run_job_with_recorder

    assert_equal 1, calls.size
    assert_includes calls.first[:title], "manquante"
  end

  test "répertoire de sauvegarde absent ⇒ alerte" do
    calls = run_job_with_recorder

    assert_equal 1, calls.size
    assert_includes calls.first[:title], "introuvable"
  end

  test "fichier vide ⇒ alerte taille anormale" do
    create_backup(size: 0)

    calls = run_job_with_recorder

    assert_equal 1, calls.size
    assert_includes calls.first[:title], "taille anormale"
  end

  test "fichier sous le seuil minimal ⇒ alerte" do
    create_backup(size: 512)

    calls = run_job_with_recorder

    assert_equal 1, calls.size
    assert_includes calls.first[:title], "taille anormale"
  end

  test "checksum absent ⇒ alerte" do
    create_backup(checksum: false)

    calls = run_job_with_recorder

    assert_equal 1, calls.size
    assert_includes calls.first[:title], "checksum"
  end

  test "checksum incorrect ⇒ alerte" do
    path = create_backup(checksum: false)
    File.write("#{path}.sha256", "#{'0' * 64}  #{File.basename(path)}\n")

    calls = run_job_with_recorder

    assert_equal 1, calls.size
    assert_includes calls.first[:title], "checksum"
  end

  test "la sauvegarde la plus récente est celle contrôlée" do
    create_backup(name: "bipcarte_production-20261213-023000.sql.gz.enc", age_hours: 30)
    create_backup(name: "bipcarte_production-20261214-023000.sql.gz.enc", age_hours: 1)

    calls = run_job_with_recorder

    assert_empty calls
  end

  test "seuil d'âge et taille configurables par env" do
    create_backup(age_hours: 10, size: 512)
    ENV["BACKUP_MAX_AGE_HOURS"] = "6"
    ENV["BACKUP_MIN_BYTES"] = "256"

    calls = run_job_with_recorder

    assert_equal 1, calls.size
    assert_includes calls.first[:title], "trop ancienne"
  end

  test "sans BACKUP_DIR configuré ⇒ no-op documenté, aucune alerte" do
    ENV.delete("BACKUP_DIR")

    calls = run_job_with_recorder

    assert_empty calls
  end

  test "double exécution concurrente : le verrou consultatif bloque la seconde, une seule alerte" do
    create_backup(age_hours: 30)

    # Session PostgreSQL distincte (hors pool Rails) qui détient le verrou,
    # comme une autre exécution du job en cours.
    config = ActiveRecord::Base.connection_db_config.configuration_hash.compact
    holder = PG.connect(
      host: config[:host],
      port: config[:port],
      dbname: config[:database],
      user: config[:username],
      password: config[:password]
    )
    holder.exec("SELECT pg_advisory_lock(#{BackupFreshnessCheckJob::LOCK_KEY})")

    calls = run_job_with_recorder

    assert_empty calls, "le job ne doit pas alerter quand une autre exécution détient le verrou"
  ensure
    if holder
      holder.exec("SELECT pg_advisory_unlock(#{BackupFreshnessCheckJob::LOCK_KEY})")
      holder.close
    end
  end

  test "le verrou est libéré après exécution (exécution suivante non bloquée)" do
    create_backup(age_hours: 30)

    first = run_job_with_recorder
    second = run_job_with_recorder

    assert_equal 1, first.size
    assert_equal 1, second.size
  end

  test "un échec d'AlertNotifier ne fait pas planter le job" do
    create_backup(age_hours: 30)

    assert_nothing_raised do
      with_alert_notifier(->(**_) { raise "webhook down" }) { BackupFreshnessCheckJob.perform_now }
    end
  end
end
