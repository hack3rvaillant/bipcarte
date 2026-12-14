ENV["RAILS_ENV"] ||= "test"

# Couverture de code — SimpleCov (voir QUALITE.md).
# La suite de tests échoue si la couverture passe sous le seuil ou si elle baisse
# par rapport au dernier run (cliquet anti-régression).
if ENV["NO_COVERAGE"] != "1"
  require "simplecov"
  SimpleCov.start "rails" do
    enable_coverage :branch
    track_files "app/**/*.rb"
    add_filter "/test/"
    add_filter "/config/"
    add_filter "/db/"
    add_filter "/vendor/"

    # Cliquet : ne jamais descendre sous le seuil (défauts actuels : 90 % lignes, 60 % branches)
    # ni sous le run précédent (refuse_coverage_drop).
    minimum_coverage line: Integer(ENV.fetch("COVERAGE_MIN_LINE", "90")),
                     branch: Integer(ENV.fetch("COVERAGE_MIN_BRANCH", "60"))
    refuse_coverage_drop
    coverage_dir "coverage"
  end
end

require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers.
    # SimpleCov : chaque worker écrit son propre jeu de résultats, fusionné au final
    # (sans nom de commande distinct, les workers s'écraseraient et la couverture
    # paraîtrait artificiellement basse).
    parallelize(workers: :number_of_processors) do |worker|
      SimpleCov.command_name "Minitest-worker-#{worker}" if defined?(SimpleCov) && ENV["NO_COVERAGE"] != "1"
    end

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Add more helper methods to be used by all tests here...
  end
end
