require "test_helper"
require "open3"
require "tmpdir"

# Verrouille la table de vérité de bin/docker-entrypoint : db:prepare (et db:seed si
# RUN_SEED=true) uniquement pour la commande web (`./bin/thrust` ou `./bin/rails server`),
# jamais pour console/runner, puis exec de la commande demandée.
class DockerEntrypointTest < ActiveSupport::TestCase
  ENTRYPOINT_PATH = Rails.root.join("bin/docker-entrypoint")

  setup do
    @tmpdir = Dir.mktmpdir("docker-entrypoint-test")
    @log_path = File.join(@tmpdir, "calls.log")
    File.write(@log_path, "")
    FileUtils.mkdir_p(File.join(@tmpdir, "bin"))
    write_stub("bin/rails", "rails")
    write_stub("bin/thrust", "thrust")
    FileUtils.cp(ENTRYPOINT_PATH, File.join(@tmpdir, "bin/docker-entrypoint"))
    File.chmod(0o755, File.join(@tmpdir, "bin/docker-entrypoint"))
  end

  teardown do
    FileUtils.remove_entry(@tmpdir)
  end

  test "le script est syntaxiquement valide" do
    _out, err, status = Open3.capture3("sh", "-n", ENTRYPOINT_PATH.to_s)
    assert status.success?, "sh -n a échoué : #{err}"
  end

  test "./bin/thrust sans RUN_SEED : db:prepare puis exec thrust, pas de seed" do
    run_entrypoint("./bin/thrust")
    assert_equal [ "rails db:prepare", "thrust" ], calls
  end

  test "./bin/thrust avec RUN_SEED=true : db:prepare, db:seed puis exec thrust" do
    run_entrypoint("./bin/thrust", "RUN_SEED" => "true")
    assert_equal [ "rails db:prepare", "rails db:seed", "thrust" ], calls
  end

  test "./bin/rails server : db:prepare puis exec rails server" do
    run_entrypoint("./bin/rails", "server")
    assert_equal [ "rails db:prepare", "rails server" ], calls
  end

  test "./bin/rails server avec RUN_SEED=true : db:prepare, db:seed puis exec rails server" do
    run_entrypoint("./bin/rails", "server", "RUN_SEED" => "true")
    assert_equal [ "rails db:prepare", "rails db:seed", "rails server" ], calls
  end

  test "./bin/rails console : aucune préparation de base, exec direct" do
    run_entrypoint("./bin/rails", "console")
    assert_equal [ "rails console" ], calls
  end

  test "./bin/rails runner : aucune préparation de base" do
    run_entrypoint("./bin/rails", "runner", "puts 1")
    assert_equal [ "rails runner puts 1" ], calls
  end

  private
    def write_stub(relative_path, label)
      path = File.join(@tmpdir, relative_path)
      File.write(path, <<~SH)
        #!/bin/sh
        printf '%s %s\\n' "#{label}" "$*" | sed 's/ $//' >> "#{@log_path}"
      SH
      File.chmod(0o755, path)
    end

    def run_entrypoint(*args)
      env = { "RUN_SEED" => nil }.merge(args.last.is_a?(Hash) ? args.pop : {})
      out, err, status = Open3.capture3(env, "sh", "bin/docker-entrypoint", *args, chdir: @tmpdir)
      assert status.success?, "entrypoint échoué :\nstdout: #{out}\nstderr: #{err}"
    end

    def calls
      File.readlines(@log_path, chomp: true).reject(&:empty?)
    end
end
