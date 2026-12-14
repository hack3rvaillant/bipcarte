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
require "view_component/test_helpers"
require_relative "test_helpers/authentication_helper"

# Hachage bcrypt accéléré en test (les fixtures et les créations de User).
ActiveModel::SecurePassword.min_cost = true

module ActiveSupport
  class TestCase
    # Suite exécutée en un seul processus : les workers parallèles de Rails
    # (fork + exit!) ne déclenchent pas les hooks at_exit de SimpleCov, ce qui
    # faisait tomber la couverture mesurée à 0 % et cassait le cliquet.
    # La suite reste rapide (< 2 s) ; réévaluer si elle dépasse ~2 min.
    parallelize(workers: 1)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    include AuthenticationHelper
    # Tests unitaires de ViewComponents : render_inline + matchers Capybara
    # (voir docs/architecture/vues-viewcomponents.md).
    include ViewComponent::TestHelpers

    setup do
      # Le rate-limit du login s'appuie sur Rails.cache (memory_store en test) :
      # on repart d'un cache vide pour que les tests soient indépendants.
      Rails.cache.clear
    end
  end
end

# Comptage de requêtes SQL (backpressure : borne les N+1).
module QueryCountTestHelper
  def count_queries
    count = 0
    callback = lambda do |*, payload|
      count += 1 unless payload[:name] == "SCHEMA" || payload[:cached]
    end
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { yield }
    count
  end
end

ActiveSupport::TestCase.include QueryCountTestHelper
