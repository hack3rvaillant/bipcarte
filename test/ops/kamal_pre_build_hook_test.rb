require "test_helper"
require "open3"
require "json"
require "tmpdir"
require "rbconfig"
require "kamal"

# Verrouille .kamal/hooks/pre-build : le builder buildx créé par le hook doit être
# exactement celui que Kamal inspecte (sinon Kamal recrée le sien sans network=host
# et le push vers le registre local 127.0.0.1:5001 échoue), et le hook doit vérifier
# la configuration réelle du builder, pas seulement son existence.
class KamalPreBuildHookTest < ActiveSupport::TestCase
  HOOK_PATH = Rails.root.join(".kamal/hooks/pre-build")

  # Secrets factices pour Kamal 2.13 (create_from charge désormais les secrets)
  # et pour le hook pre-build, qui relit les mêmes fichiers. Écrits uniquement
  # dans @tmpdir/.kamal (cwd des tests et du hook) : jamais dans le dépôt.
  STUB_SECRETS = {
    "RAILS_MASTER_KEY" => "test-rails-master-key",
    "SECRET_KEY_BASE" => "test-secret-key-base",
    "POSTGRES_PASSWORD" => "test-postgres-password",
    "ADMIN_PASSWORD" => "test-admin-password",
    "REGISTRY_USERNAME" => "registry",
    "REGISTRY_PASSWORD" => "test-registry-password",
    "OPS_ALERT_WEBHOOK_URL" => "https://example.invalid/hook",
    "OPS_ALERT_EMAIL" => "ops@example.invalid",
    "OPS_ALERT_FROM" => "alertes@example.invalid",
    "SMTP_ADDRESS" => "smtp.example.invalid",
    "SMTP_PORT" => "587",
    "SMTP_USERNAME" => "test-smtp-user",
    "SMTP_PASSWORD" => "test-smtp-password",
    "HOSTINGER_EMAIL_API_KEY" => "test-hostinger-key"
  }.freeze

  STUB_STAGING_SECRETS = {
    "STAGING_BASIC_AUTH_USER" => "staging",
    "STAGING_BASIC_AUTH_PASSWORD" => "test-staging-password"
  }.freeze

  FAKE_DOCKER = <<~RUBY
    #!#{RbConfig.ruby}
    require "json"
    require "fileutils"

    state_dir = ENV.fetch("FAKE_DOCKER_STATE")
    FileUtils.mkdir_p(state_dir)
    File.open(ENV.fetch("FAKE_DOCKER_LOG"), "a") { |f| f.puts ARGV.join(" ") }

    args = ARGV.dup
    context_prefix = nil
    if args.first == "--context"
      context_prefix = args[1]
      args.shift(2)
    end

    builder_path = ->(name) { File.join(state_dir, "builder_\#{name}.json") }
    context_path = ->(name) { File.join(state_dir, "context_\#{name}") }

    if args[0] == "buildx" && args[1] == "inspect"
      name = args.last
      if File.exist?(builder_path.call(name))
        data = JSON.parse(File.read(builder_path.call(name)))
        puts "Name: \#{name}"
        puts "Endpoint: \#{data["endpoint"]}"
        puts "Driver Options: network=\#{data["network"]}"
        exit 0
      end
      exit 1
    elsif args[0] == "buildx" && args[1] == "rm"
      FileUtils.rm_f(builder_path.call(args[2]))
      exit 0
    elsif args[0] == "buildx" && args[1] == "create"
      name = args[args.index("--name") + 1]
      context_name = args.last
      network = args.include?("network=host") ? "host" : "default"
      File.write(builder_path.call(name), JSON.generate({ endpoint: context_name, network: network }))
      exit 0
    elsif args[0] == "context" && args[1] == "inspect"
      name = args[2]
      if File.exist?(context_path.call(name))
        remote = File.read(context_path.call(name)).strip
        puts args.include?("--format") ? remote : "{\\"Name\\": \\"\#{name}\\"}"
        exit 0
      end
      exit 1
    elsif args[0] == "context" && args[1] == "rm"
      FileUtils.rm_f(context_path.call(args[2]))
      exit 0
    elsif args[0] == "context" && args[1] == "create"
      name = args[2]
      File.write(context_path.call(name), args.last.sub("host=", ""))
      exit 0
    elsif args[0] == "inspect" && args[1] == "--format"
      container = args.last
      name = container.sub("buildx_buildkit_", "").sub(/0\\z/, "")
      if File.exist?(builder_path.call(name))
        puts JSON.parse(File.read(builder_path.call(name)))["network"]
        exit 0
      end
      exit 1
    else
      exit 1
    end
  RUBY

  setup do
    @tmpdir = Dir.mktmpdir("kamal-hook-test")
    @state_dir = File.join(@tmpdir, "state")
    @log_path = File.join(@tmpdir, "docker.log")
    File.write(@log_path, "")
    FileUtils.mkdir_p(@state_dir)
    bin_dir = File.join(@tmpdir, "bin")
    FileUtils.mkdir_p(bin_dir)
    fake_docker = File.join(bin_dir, "docker")
    File.write(fake_docker, FAKE_DOCKER)
    File.chmod(0o755, fake_docker)
    @env = {
      "PATH" => "#{bin_dir}:#{ENV.fetch("PATH")}",
      "FAKE_DOCKER_STATE" => @state_dir,
      "FAKE_DOCKER_LOG" => @log_path,
      "KAMAL_HOSTS" => "187.124.40.70"
    }
    @secrets_path = File.join(@tmpdir, ".kamal", "secrets")
    FileUtils.mkdir_p(File.dirname(@secrets_path))
    write_secrets
  end

  teardown do
    FileUtils.remove_entry(@tmpdir)
  end

  test "le hook est syntaxiquement valide" do
    _out, err, status = Open3.capture3("sh", "-n", HOOK_PATH.to_s)
    assert status.success?, "sh -n a échoué : #{err}"
  end

  test "le nom de builder du hook est identique à celui calculé par Kamal (prod et staging)" do
    [ nil, "staging" ].each do |destination|
      expected = kamal_builder_name(destination)
      assert_match(/\Akamal-remote-ssh---root-187-124-40-70-[0-9a-f]{12}\z/, expected)
      assert_hook_creates_builder_named(expected, env: destination ? { "KAMAL_DESTINATION" => destination } : {})
    end
  end

  test "le digest du builder suit le compte registry déclaré dans les secrets" do
    initial_name = kamal_builder_name(nil)
    write_secrets(common_overrides: { "REGISTRY_USERNAME" => "autre-compte" })
    expected_name = kamal_builder_name(nil)

    assert_not_equal initial_name, expected_name
    assert_hook_creates_builder_named(expected_name)
  end

  test "le hook lit le secret de la destination (staging) en priorité, comme Kamal" do
    prod_name = kamal_builder_name(nil)
    write_secrets(staging_overrides: { "REGISTRY_USERNAME" => "staging-registry" })
    staging_name = kamal_builder_name("staging")

    assert_not_equal prod_name, staging_name
    assert_hook_creates_builder_named(staging_name, env: { "KAMAL_DESTINATION" => "staging" })
  end

  test "le fichier .kamal/secrets (prod) surcharge REGISTRY_USERNAME de secrets-common, comme Kamal" do
    common_name = kamal_builder_name(nil)
    write_secrets(prod_overrides: { "REGISTRY_USERNAME" => "prod-registry" })
    prod_name = kamal_builder_name(nil)

    assert_not_equal common_name, prod_name
    assert_hook_creates_builder_named(prod_name)
  end

  test "staging sans surcharge reprend REGISTRY_USERNAME de secrets-common" do
    prod_name = kamal_builder_name(nil)
    staging_name = kamal_builder_name("staging")

    assert_equal prod_name, staging_name
    assert_hook_creates_builder_named(staging_name, env: { "KAMAL_DESTINATION" => "staging" })
  end

  test "le hook lit export, guillemets et commentaire de fin de ligne comme Kamal" do
    path = "#{@secrets_path}-common"
    write_dotenv(path, STUB_SECRETS)
    File.open(path, "a") { |f| f.puts "export REGISTRY_USERNAME=\"registry-commente\" # commentaire" }

    assert_hook_creates_builder_named(kamal_builder_name(nil))
  end

  test "REGISTRY_USERNAME absent : le hook échoue explicitement sans créer de builder" do
    write_secrets(common_overrides: { "REGISTRY_USERNAME" => nil })

    _out, err, status = run_hook_result

    refute status.success?, "le hook aurait dû échouer sans REGISTRY_USERNAME"
    assert_match(/REGISTRY_USERNAME/, err)
    assert_empty docker_calls
  end

  test "REGISTRY_USERNAME vide dans le fichier prioritaire : échec explicite, pas de repli sur secrets-common" do
    write_secrets(prod_overrides: { "REGISTRY_USERNAME" => "" })

    _out, err, status = run_hook_result

    refute status.success?, "le hook aurait dû refuser une valeur vide"
    assert_match(/REGISTRY_USERNAME est vide/, err)
    assert_empty docker_calls
  end

  test "REGISTRY_USERNAME avec substitution dynamique : échec explicite sans créer de builder" do
    write_secrets(common_overrides: { "REGISTRY_USERNAME" => "${REGISTRY_USER}" })

    _out, err, status = run_hook_result

    refute status.success?, "le hook aurait dû refuser une substitution non gérée"
    assert_match(/substitution dynamique non gérée/, err)
    assert_empty docker_calls
  end

  test "builder absent : le hook crée le contexte et le builder avec network=host" do
    run_hook
    calls = docker_calls
    name = kamal_builder_name(nil)
    context = "#{name}-context"

    assert_includes calls, "context create #{context} --description #{name} host --docker host=ssh://root@187.124.40.70"
    assert_includes calls, "buildx create --name #{name} --driver docker-container --driver-opt network=host #{context}"
  end

  test "builder conforme (endpoint, contexte et réseau host) : le hook ne touche à rien" do
    seed_builder(network: "host")
    run_hook
    assert_empty docker_calls.grep(/\b(create|rm)\b/)
  end

  test "builder existant sans network=host : le hook le supprime et le recrée" do
    seed_builder(network: "bridge")
    run_hook
    calls = docker_calls
    name = kamal_builder_name(nil)
    context = "#{name}-context"

    assert_includes calls, "buildx rm #{name}"
    assert_includes calls, "buildx create --name #{name} --driver docker-container --driver-opt network=host #{context}"
    refute_includes calls, "context create #{context} --description #{name} host --docker host=ssh://root@187.124.40.70"
    assert_equal "host", inserted_network
  end

  test "contexte existant pointant vers un autre hôte : le hook le recrée" do
    seed_builder(network: "host", remote: "ssh://root@10.0.0.99")
    run_hook
    calls = docker_calls
    name = kamal_builder_name(nil)
    context = "#{name}-context"

    assert_includes calls, "context rm #{context}"
    assert_includes calls, "context create #{context} --description #{name} host --docker host=ssh://root@187.124.40.70"
    assert_includes calls, "buildx rm #{name}"
  end

  test "sans KAMAL_HOSTS, le hook sort en 0 sans rien appeler" do
    @env["KAMAL_HOSTS"] = ""
    run_hook
    assert_empty docker_calls
  end

  private
    def write_secrets(common_overrides: {}, prod_overrides: {}, staging_overrides: {})
      common = STUB_SECRETS.merge(common_overrides).compact
      prod = prod_overrides.compact
      staging = STUB_STAGING_SECRETS.merge(staging_overrides).compact

      write_dotenv("#{@secrets_path}-common", common)
      write_dotenv(@secrets_path, prod)
      write_dotenv("#{@secrets_path}.staging", staging)
    end

    def write_dotenv(path, values)
      content = values.map { |key, value| "#{key}=#{value}" }.join("\n")
      File.write(path, content.empty? ? "" : "#{content}\n")
    end

    def kamal_builder_name(destination)
      previous_destination = ENV["KAMAL_DESTINATION"]
      name = Dir.chdir(@tmpdir) do
        config = Kamal::Configuration.create_from(
          config_file: Rails.root.join("config/deploy.yml"), destination: destination
        )
        inspect_builder = Kamal::Commands::Builder::Remote.new(config).inspect_builder
        inspect_builder.each_cons(4).find { |a, b, c, _| a == :docker && b == :buildx && c == :inspect }&.last
      end
      assert name.present?, "nom de builder Kamal introuvable"
      name
    ensure
      if previous_destination.nil?
        ENV.delete("KAMAL_DESTINATION")
      else
        ENV["KAMAL_DESTINATION"] = previous_destination
      end
    end

    def assert_hook_creates_builder_named(expected_name, env: {})
      FileUtils.rm_f(Dir.glob(File.join(@state_dir, "*")))
      File.write(@log_path, "")
      run_hook(env: env)
      create_call = docker_calls.find { |call| call.start_with?("buildx create") }
      assert create_call, "le hook n'a pas créé de builder"
      assert_includes create_call, "--name #{expected_name} "
      assert_includes create_call, "--driver-opt network=host"
    end

    def seed_builder(network:, remote: "ssh://root@187.124.40.70")
      name = kamal_builder_name(nil)
      context = "#{name}-context"
      File.write(File.join(@state_dir, "context_#{context}"), remote)
      File.write(
        File.join(@state_dir, "builder_#{name}.json"),
        JSON.generate({ endpoint: context, network: network })
      )
    end

    def inserted_network
      name = kamal_builder_name(nil)
      JSON.parse(File.read(File.join(@state_dir, "builder_#{name}.json")))["network"]
    end

    def run_hook(env: {})
      out, err, status = run_hook_result(env: env)
      assert status.success?, "le hook a échoué :\nstdout: #{out}\nstderr: #{err}"
    end

    def run_hook_result(env: {})
      Open3.capture3(@env.merge(env), "sh", HOOK_PATH.to_s, chdir: @tmpdir, unsetenv_others: true)
    end

    def docker_calls
      File.readlines(@log_path, chomp: true).reject(&:empty?)
    end
end
