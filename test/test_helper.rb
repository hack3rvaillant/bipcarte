ENV["RAILS_ENV"] ||= "test"

# Couverture de code — SimpleCov (voir QUALITE.md).
# La suite de tests échoue si la couverture passe sous le seuil ou si elle baisse
# par rapport au dernier run (cliquet anti-régression).
if ENV["NO_COVERAGE"] != "1"
  require "simplecov"
  SimpleCov.start "rails" do
    # Garde-fou 1.x : toute résurrection d'une API dépréciée fait échouer la suite.
    deprecations :raise
    enable_coverage :branch
    cover "app/**/*.rb"
    skip "/test/"
    skip "/config/"
    skip "/db/"
    skip "/vendor/"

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
require_relative "test_helpers/authentication_helper"
require_relative "test_helpers/solid_queue_tables_helper"
require_relative "test_helpers/rate_limit_test_helper"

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
    include RateLimitTestHelper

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

# Vérifie que chaque lien d'ancre d'un résumé d'erreurs de formulaire pointe
# vers un champ réellement rendu dans la page (COM-67, revue Inès).
module FormErrorAnchorTestHelper
  def assert_form_error_anchor_targets_exist
    links = css_select(".bip-form-errors a[href^='#']")
    assert links.any?, "aucun lien d'ancre dans .bip-form-errors"

    links.each do |link|
      target_id = link["href"].delete_prefix("#")
      assert_select "##{target_id}", count: 1,
                    message: "lien d'erreur #{link.text.strip.inspect} vers ##{target_id} sans champ cible"
    end
  end
end
ActionDispatch::IntegrationTest.include FormErrorAnchorTestHelper
