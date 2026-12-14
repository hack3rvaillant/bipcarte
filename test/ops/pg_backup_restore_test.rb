require "test_helper"
require "open3"
require "tmpdir"
require "digest"

# Scripts d'exploitation sauvegarde/restauration PostgreSQL (COM-40).
# Les tests d'intégration créent une base jetable sur le PostgreSQL local
# (mêmes identifiants que la base de test Rails, donc valables en CI).
class PgBackupRestoreTest < ActiveSupport::TestCase
  BACKUP_SCRIPT = Rails.root.join("bin/ops/pg_backup")
  RESTORE_SCRIPT = Rails.root.join("bin/ops/pg_restore")
  ENCRYPTION_KEY = "cle-de-test-uniquement-non-secrete"

  setup do
    @backup_dir = Dir.mktmpdir("bipcarte-backup-test")
    @db_env = database_env
    @suffix = "#{Process.pid}_#{SecureRandom.hex(3)}"
    @source_db = "bipcarte_backup_src_#{@suffix}"
    @target_db = "bipcarte_restore_tgt_#{@suffix}"
  end

  teardown do
    drop_database(@source_db)
    drop_database(@target_db)
    FileUtils.remove_entry(@backup_dir) if @backup_dir && Dir.exist?(@backup_dir)
  end

  def database_env
    config = ActiveRecord::Base.connection_db_config.configuration_hash.compact
    env = {}
    env["PGHOST"] = config[:host].to_s if config[:host]
    env["PGPORT"] = config[:port].to_s if config[:port]
    env["PGUSER"] = config[:username].to_s if config[:username]
    env["PGPASSWORD"] = config[:password].to_s if config[:password]
    env
  end

  def with_env(overrides)
    original = ENV.to_h.slice(*overrides.keys)
    overrides.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
    yield
  ensure
    overrides.each_key do |key|
      original.key?(key) ? ENV[key] = original[key] : ENV.delete(key)
    end
  end

  def run_script(script, args, env = {})
    full_env = @db_env.merge(env)
    Open3.capture3(full_env, script.to_s, *args)
  end

  def backup_env(extra = {})
    {
      "BACKUP_DIR" => @backup_dir,
      "BACKUP_ENCRYPTION_KEY" => ENCRYPTION_KEY,
      "BACKUP_MIN_BYTES" => "16"
    }.merge(extra)
  end

  def restore_env(extra = {})
    @db_env.merge(
      "BACKUP_ENCRYPTION_KEY" => ENCRYPTION_KEY,
      "ALLOW_PRODUCTION_RESTORE" => nil
    ).merge(extra)
  end

  def create_database(name)
    _out, err, status = Open3.capture3(@db_env, "createdb", name)
    assert status.success?, "createdb #{name} a échoué : #{err}"
  end

  def drop_database(name)
    Open3.capture3(@db_env, "dropdb", "--if-exists", name)
  end

  def psql(db, sql)
    out, err, status = Open3.capture3(@db_env, "psql", "-q", "-t", "-A", "-d", db, "-c", sql)
    assert status.success?, "psql #{db} a échoué : #{err}"
    out.strip
  end

  def create_source_database
    create_database(@source_db)
    psql(@source_db, "CREATE TABLE bkp_items(id int PRIMARY KEY, label text); " \
                     "INSERT INTO bkp_items SELECT g, 'item-' || g FROM generate_series(1, 250) g;")
  end

  def daily_dir
    File.join(@backup_dir, "production", "daily")
  end

  def weekly_dir
    File.join(@backup_dir, "production", "weekly")
  end

  def fake_pg_dump
    path = File.join(@backup_dir, "fake_pg_dump.sh")
    File.write(path, <<~SH)
      #!/usr/bin/env bash
      echo "CREATE TABLE fake_backup(id int);"
      echo "INSERT INTO fake_backup VALUES (1);"
      for i in $(seq 1 40); do echo "-- padding $i"; done
    SH
    File.chmod(0o755, path)
    path
  end

  test "le client pg_dump est aligné sur la version majeure du serveur PostgreSQL" do
    client_output, _err, status = Open3.capture3("pg_dump", "--version")
    assert status.success?, "pg_dump --version a échoué"

    client_major = client_output[/\(PostgreSQL\)\s+(\d+)/, 1].to_i
    server_major = psql("postgres", "SHOW server_version").to_i
    assert_operator client_major, :>, 0, "version pg_dump illisible : #{client_output.strip}"
    assert_operator server_major, :>, 0, "version serveur illisible"
    assert_equal server_major, client_major,
      "pg_dump (#{client_output.strip}) n'est pas de la même version majeure que le serveur " \
      "(#{server_major}) : installer postgresql-client-#{server_major} ou aligner l'image postgres"
  end

  test "les scripts sont syntaxiquement valides et exécutables" do
    [ BACKUP_SCRIPT, RESTORE_SCRIPT ].each do |script|
      _out, err, status = Open3.capture3("bash", "-n", script.to_s)
      assert status.success?, "bash -n a échoué pour #{script} : #{err}"
      assert File.executable?(script), "#{script} doit être exécutable"
    end
  end

  test "pg_backup refuse de produire un backup sans clé de chiffrement" do
    out, err, status = run_script(BACKUP_SCRIPT, %w[production bipcarte_production], backup_env("BACKUP_ENCRYPTION_KEY" => nil))

    assert_equal 2, status.exitstatus
    assert_includes err, "BACKUP_ENCRYPTION_KEY"
    assert_empty Dir.glob(File.join(@backup_dir, "**", "*.enc"))
  end

  test "pg_backup échoue (exit non nul) et ne laisse aucun fichier si le dump échoue" do
    create_source_database
    failing_dump = File.join(@backup_dir, "failing_dump.sh")
    File.write(failing_dump, "#!/usr/bin/env bash\necho 'boom' >&2\nexit 1\n")
    File.chmod(0o755, failing_dump)

    out, err, status = run_script(
      BACKUP_SCRIPT, [ "production", @source_db ],
      backup_env("PG_DUMP_BIN" => failing_dump, "OPS_ALERT_WEBHOOK_URL" => "http://127.0.0.1:1/webhook")
    )

    assert_equal 1, status.exitstatus, "stdout: #{out}"
    assert_includes err, "pg_dump a échoué"
    assert_empty Dir.glob(File.join(@backup_dir, "**", "*.sql.gz.enc"))
    assert_empty Dir.glob(File.join(@backup_dir, "**", "*.tmp*"))
    assert_empty Dir.glob(File.join(@backup_dir, ".tmp-backup.*"))
  end

  test "pg_backup produit un dump réel chiffré, vérifiable, sans clair résiduel" do
    create_source_database

    out, err, status = run_script(BACKUP_SCRIPT, [ "production", @source_db ], backup_env("BACKUP_NOW" => "20261214-023000"))

    assert_equal 0, status.exitstatus, "stdout: #{out}\nstderr: #{err}"
    encrypted = Dir.glob(File.join(daily_dir, "*.sql.gz.enc"))
    assert_equal 1, encrypted.size
    backup = encrypted.first
    assert_equal "#{@source_db}-20261214-023000.sql.gz.enc", File.basename(backup)
    assert File.exist?("#{backup}.sha256")
    assert_equal Digest::SHA256.file(backup).hexdigest, File.read("#{backup}.sha256").split.first

    # Aucun fichier en clair ne subsiste dans le répertoire de sauvegarde.
    assert_empty Dir.glob(File.join(@backup_dir, "**", "*.sql"))
    assert_empty Dir.glob(File.join(@backup_dir, "**", "*.sql.gz"))
    assert_empty Dir.glob(File.join(@backup_dir, "**", "*.tmp*"))

    # Permissions restrictives (umask 077).
    assert_equal 0o600, File.stat(backup).mode & 0o777
    assert_equal 0o700, File.stat(daily_dir).mode & 0o777

    # Déchiffrable avec la clé, décompresse et contient bien les données.
    decrypted_gz = File.join(@backup_dir, "verif.sql.gz")
    _dout, derr, dstatus = Open3.capture3(
      { "BACKUP_ENCRYPTION_KEY" => ENCRYPTION_KEY },
      "openssl", "enc", "-d", "-aes-256-cbc", "-pbkdf2", "-salt",
      "-pass", "env:BACKUP_ENCRYPTION_KEY", "-in", backup, "-out", decrypted_gz
    )
    assert dstatus.success?, "déchiffrement échoué : #{derr}"
    sql = IO.popen([ "gzip", "-dc", decrypted_gz ], &:read)
    assert_includes sql, "bkp_items"
    assert_includes sql, "item-250"
  end

  test "pg_backup échoue si le dump est sous le seuil minimal" do
    create_source_database

    _out, err, status = run_script(
      BACKUP_SCRIPT, [ "production", @source_db ],
      backup_env("BACKUP_NOW" => "20261214-023000", "BACKUP_MIN_BYTES" => "100000000")
    )

    assert_equal 1, status.exitstatus
    assert_includes err, "trop petit"
    assert_empty Dir.glob(File.join(@backup_dir, "**", "*.sql.gz.enc"))
  end

  test "rotation : conserve 7 quotidiennes et 4 hebdomadaires, supprime les plus anciennes" do
    FileUtils.mkdir_p([ daily_dir, weekly_dir ])
    8.times do |i|
      day = format("202612%02d", i + 1)
      base = File.join(daily_dir, "bipcarte_production-#{day}-023000.sql.gz.enc")
      File.write(base, "old")
      File.write("#{base}.sha256", "abc  #{File.basename(base)}\n")
    end
    5.times do |i|
      day = format("202611%02d", i + 1)
      base = File.join(weekly_dir, "bipcarte_production-weekly-#{day}-023000.sql.gz.enc")
      File.write(base, "old")
      File.write("#{base}.sha256", "abc  #{File.basename(base)}\n")
    end

    out, err, status = run_script(
      BACKUP_SCRIPT, %w[production bipcarte_production],
      backup_env(
        "PG_DUMP_BIN" => fake_pg_dump,
        "BACKUP_NOW" => "20261214-023000",
        "BACKUP_FORCE_WEEKLY" => "1"
      )
    )

    assert_equal 0, status.exitstatus, "stdout: #{out}\nstderr: #{err}"
    dailies = Dir.glob(File.join(daily_dir, "*.sql.gz.enc")).map { |f| File.basename(f) }.sort
    weeklies = Dir.glob(File.join(weekly_dir, "*.sql.gz.enc")).map { |f| File.basename(f) }.sort
    assert_equal 7, dailies.size
    assert_equal 4, weeklies.size
    assert_includes dailies, "bipcarte_production-20261214-023000.sql.gz.enc"
    refute_includes dailies, "bipcarte_production-20261201-023000.sql.gz.enc"
    refute_includes dailies, "bipcarte_production-20261202-023000.sql.gz.enc"
    assert_includes weeklies, "bipcarte_production-weekly-20261214-023000.sql.gz.enc"
    refute_includes weeklies, "bipcarte_production-weekly-20261101-023000.sql.gz.enc"
    # Chaque sauvegarde restante a son checksum, aucun orphelin.
    assert_equal 7, Dir.glob(File.join(daily_dir, "*.sha256")).size
    assert_equal 4, Dir.glob(File.join(weekly_dir, "*.sha256")).size
  end

  test "idempotence : rejouer le même jour remplace la sauvegarde du jour sans doublon" do
    env = backup_env("PG_DUMP_BIN" => fake_pg_dump, "BACKUP_NOW" => "20261214-023000")

    2.times do
      out, err, status = run_script(BACKUP_SCRIPT, %w[production bipcarte_production], env)
      assert_equal 0, status.exitstatus, "stdout: #{out}\nstderr: #{err}"
    end

    dailies = Dir.glob(File.join(daily_dir, "bipcarte_production-20261214-*.sql.gz.enc"))
    assert_equal 1, dailies.size
    assert_equal 1, Dir.glob(File.join(daily_dir, "*.sha256")).size
  end

  test "copie hebdomadaire automatique le dimanche, pas le lundi" do
    # 2026-12-13 est un dimanche UTC ; 2026-12-14 un lundi.
    _out, err, status = run_script(
      BACKUP_SCRIPT, %w[production bipcarte_production],
      backup_env("PG_DUMP_BIN" => fake_pg_dump, "BACKUP_NOW" => "20261213-023000")
    )
    assert_equal 0, status.exitstatus, err
    assert_equal 1, Dir.glob(File.join(weekly_dir, "*.sql.gz.enc")).size

    FileUtils.rm_rf(File.join(@backup_dir, "production"))
    _out, err, status = run_script(
      BACKUP_SCRIPT, %w[production bipcarte_production],
      backup_env("PG_DUMP_BIN" => fake_pg_dump, "BACKUP_NOW" => "20261214-023000")
    )
    assert_equal 0, status.exitstatus, err
    assert_equal 1, Dir.glob(File.join(daily_dir, "*.sql.gz.enc")).size
    assert_empty Dir.glob(File.join(weekly_dir, "*.sql.gz.enc"))
  end

  test "pg_backup rejette un environnement ou un nom de base invalide" do
    %w[dev;rm bipcarte\x27].each do |bad|
      _out, _err, status = run_script(BACKUP_SCRIPT, [ bad, "bipcarte_production" ], backup_env)
      assert_equal 2, status.exitstatus
    end
  end

  test "pg_restore exige une confirmation explicite et refuse la prod par défaut" do
    create_source_database
    _out, err, status = run_script(
      BACKUP_SCRIPT, [ "production", @source_db ],
      backup_env("BACKUP_NOW" => "20261214-023000")
    )
    assert_equal 0, status.exitstatus, err
    backup = Dir.glob(File.join(daily_dir, "*.sql.gz.enc")).first

    # Sans --confirm : refus (erreur d'usage, exit 2).
    out, err, status = run_script(RESTORE_SCRIPT, [ backup, @target_db ], restore_env)
    assert_equal 2, status.exitstatus
    assert_includes err, "Usage"
    assert_equal "", psql_default_db_listing(@target_db)

    # Confirmation sur une autre base : refus.
    _out, err, status = run_script(RESTORE_SCRIPT, [ backup, @target_db, "--confirm", "autre_base" ], restore_env)
    assert_equal 1, status.exitstatus
    assert_includes err, "confirmation"

    # Base de production : refusée sans ALLOW_PRODUCTION_RESTORE=yes.
    _out, err, status = run_script(
      RESTORE_SCRIPT,
      [ backup, "bipcarte_production", "--confirm", "bipcarte_production" ],
      restore_env
    )
    assert_equal 1, status.exitstatus
    assert_includes err, "ALLOW_PRODUCTION_RESTORE"
  end

  def psql_default_db_listing(db_name)
    out, _err, status = Open3.capture3(@db_env, "psql", "-q", "-t", "-A", "-d", "postgres",
                              "-c", "SELECT 1 FROM pg_database WHERE datname = '#{db_name}'")
    status.success? ? out.strip : ""
  end

  test "pg_restore restaure un dump réel dans une base jetable (--recreate) avec les bonnes lignes" do
    create_source_database
    out, err, status = run_script(
      BACKUP_SCRIPT, [ "production", @source_db ],
      backup_env("BACKUP_NOW" => "20261214-023000")
    )
    assert_equal 0, status.exitstatus, "stdout: #{out}\nstderr: #{err}"
    backup = Dir.glob(File.join(daily_dir, "*.sql.gz.enc")).first

    # Base cible préexistante avec une table parasite : --recreate la supprime.
    create_database(@target_db)
    psql(@target_db, "CREATE TABLE parasite(id int); INSERT INTO parasite VALUES (42);")

    out, err, status = run_script(
      RESTORE_SCRIPT,
      [ backup, @target_db, "--confirm", @target_db, "--recreate" ],
      restore_env
    )

    assert_equal 0, status.exitstatus, "stdout: #{out}\nstderr: #{err}"
    assert_includes err, "OK restauration"
    assert_equal "250", psql(@target_db, "SELECT count(*) FROM bkp_items")
    assert_equal "item-250", psql(@target_db, "SELECT label FROM bkp_items WHERE id = 250")
    assert_equal "0", psql(@target_db, "SELECT count(*) FROM pg_tables WHERE tablename = 'parasite'")
  end

  test "pg_restore refuse un dump altéré (checksum invalide) et une mauvaise clé" do
    create_source_database
    _out, err, status = run_script(
      BACKUP_SCRIPT, [ "production", @source_db ],
      backup_env("BACKUP_NOW" => "20261214-023000")
    )
    assert_equal 0, status.exitstatus, err
    backup = Dir.glob(File.join(daily_dir, "*.sql.gz.enc")).first

    # Clé incorrecte : le checksum passe mais le déchiffrement échoue (ou, très
    # rarement, le padding CBC passe par hasard et gzip -t détecte le corrompu).
    _out, err, status = run_script(
      RESTORE_SCRIPT,
      [ backup, @target_db, "--confirm", @target_db, "--recreate" ],
      restore_env("BACKUP_ENCRYPTION_KEY" => "mauvaise-cle")
    )
    assert_equal 1, status.exitstatus
    assert_match(/déchiffrement échoué|gzip corrompue/, err)
    assert_equal "", psql_default_db_listing(@target_db)

    # Fichier altéré : le checksum bloque avant déchiffrement.
    File.write(backup, File.read(backup) + "corruption")
    _out, err, status = run_script(
      RESTORE_SCRIPT,
      [ backup, @target_db, "--confirm", @target_db, "--recreate" ],
      restore_env
    )
    assert_equal 1, status.exitstatus
    assert_includes err, "checksum invalide"
  end

  test "pg_backup avec BACKUP_DOCKER_CONTAINER passe par docker exec sans mot de passe en argv" do
    fake_bin = File.join(@backup_dir, "fakebin")
    args_file = File.join(@backup_dir, "docker_args.txt")
    FileUtils.mkdir_p(fake_bin)
    docker = File.join(fake_bin, "docker")
    File.write(docker, <<~SH)
      #!/usr/bin/env bash
      printf '%s\\n' "$@" >> "#{args_file}"
      echo "CREATE TABLE fake_docker(id int);"
      for i in $(seq 1 40); do echo "-- padding $i"; done
    SH
    File.chmod(0o755, docker)

    _out, err, status = run_script(
      BACKUP_SCRIPT, %w[production bipcarte_production],
      backup_env(
        "PATH" => "#{fake_bin}:#{ENV.fetch('PATH')}",
        "BACKUP_DOCKER_CONTAINER" => "bipcarte-db",
        "PGUSER" => "bipcarte",
        "PGPASSWORD" => "mot-de-passe-tres-secret",
        "BACKUP_NOW" => "20261214-023000"
      )
    )

    assert_equal 0, status.exitstatus, "stderr: #{err}"
    args = File.read(args_file).lines.map(&:chomp)
    assert_equal [ "-e", "PGPASSWORD", "bipcarte-db" ], args[1, 3], "arguments docker inattendus : #{args.inspect}"
    refute args.any? { |arg| arg.include?("mot-de-passe-tres-secret") },
      "le mot de passe ne doit jamais apparaître en argv : #{args.inspect}"
    assert_equal 1, Dir.glob(File.join(daily_dir, "*.sql.gz.enc")).size
  end

  test "pg_restore refuse --recreate sur la production avant toute commande destructive" do
    create_source_database
    _out, err, status = run_script(
      BACKUP_SCRIPT, [ "production", @source_db ],
      backup_env("BACKUP_NOW" => "20261214-023000")
    )
    assert_equal 0, status.exitstatus, err
    backup = Dir.glob(File.join(daily_dir, "*.sql.gz.enc")).first

    marker = File.join(@backup_dir, "destructive_called")
    fake_bin = File.join(@backup_dir, "fakebin")
    FileUtils.mkdir_p(fake_bin)
    %w[dropdb createdb psql].each do |command|
      path = File.join(fake_bin, command)
      File.write(path, "#!/usr/bin/env bash\necho #{command} >> \"#{marker}\"\nexit 0\n")
      File.chmod(0o755, path)
    end

    _out, err, status = run_script(
      RESTORE_SCRIPT,
      [ backup, "bipcarte_production", "--confirm", "bipcarte_production", "--recreate" ],
      restore_env("PATH" => "#{fake_bin}:#{ENV.fetch('PATH')}")
    )

    assert_equal 1, status.exitstatus
    assert_includes err, "ALLOW_PRODUCTION_RESTORE"
    refute File.exist?(marker), "aucune commande destructive ne doit être lancée avant le refus"
  end
end
