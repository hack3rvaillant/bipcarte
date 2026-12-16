require "test_helper"

class RateLimitPoliciesTest < ActiveSupport::TestCase
  test "le registre déclare les surfaces existantes avec leur seuil, fenêtre, clé et stockage" do
    expected = {
      customer_order: { to: 1, within: 5, storage: :database, key: :table_id, fail_mode: :fail_closed, response: :json_429 },
      customer_order_anti_flood: { to: 20, within: 60, storage: :cache, key: :table_id, fail_mode: :fail_open,
                                   response: :json_429 },
      staff_order: { to: 30, within: 60, storage: :database, key: :restaurant_id, fail_mode: :fail_closed, response: :html_429 },
      menu_import: { to: 5, within: 3600, storage: :database, key: :restaurant_id, fail_mode: :fail_closed,
                     response: :html_429, in_flight_limit: 2 },
      admin_login_ip: { to: 10, within: 180, storage: :cache, key: :remote_ip, fail_mode: :fail_closed, response: :html_429 },
      admin_login_account: { to: 5, within: 900, storage: :cache, key: :email_hash, fail_mode: :fail_closed,
                             response: :html_429 },
      admin_account_delete: { to: 5, within: 900, storage: :cache, key: :user_id, fail_mode: :fail_closed,
                              response: :html_429 },
      demo_request_ip: { to: 5, within: 600, storage: :cache, key: :remote_ip, fail_mode: :fail_open, response: :redirect_alert },
      registration_ip: { to: 5, within: 600, storage: :cache, key: :remote_ip, fail_mode: :fail_open, response: :html_429 },
      demo_data: { to: 10, within: 3600, storage: :cache, key: :restaurant_id, fail_mode: :fail_open, response: :html_429 },
      menu_availability: { to: 30, within: 60, storage: :cache, key: :table_token, fail_mode: :fail_open, response: :json_429 },
      customer_menu: { to: 60, within: 60, storage: :cache, key: :remote_ip, fail_mode: :fail_open, response: :html_429 },
      authenticated_envelope: { to: 300, within: 60, storage: :cache, key: :user_id, fail_mode: :fail_open, response: :html_429 }
    }

    expected.each do |name, attributes|
      policy = RateLimit::Policies.fetch(name)
      assert_equal name, policy.name
      attributes.each { |field, value| assert_equal value, policy.public_send(field), "#{name}.#{field}" }
    end
  end

  test "fetch accepte un symbole ou une chaîne et lève une erreur explicite pour une politique inconnue" do
    assert_equal RateLimit::Policies.fetch(:customer_order), RateLimit::Policies.fetch("customer_order")

    error = assert_raises(KeyError) { RateLimit::Policies.fetch(:inconnue) }
    assert_match(/Politique de rate limiting inconnue/, error.message)
  end

  test "all et names exposent exactement le registre" do
    assert_equal %i[customer_order customer_order_anti_flood staff_order menu_import admin_login_ip admin_login_account
                    admin_account_delete demo_request_ip registration_ip demo_data menu_availability customer_menu
                    authenticated_envelope].sort,
      RateLimit::Policies.names.sort
    assert_equal 13, RateLimit::Policies.all.size
    assert_equal RateLimit::Policies.names.sort, RateLimit::Policies.all.map(&:name).sort
  end

  test "chaque politique est valide : stockage, politique de panne et format de réponse connus" do
    RateLimit::Policies.all.each do |policy|
      assert_includes %i[database cache], policy.storage, policy.name
      assert_includes %i[fail_closed fail_open], policy.fail_mode, policy.name
      assert_includes %i[json_429 html_429 redirect_alert service_unavailable], policy.response, policy.name
      assert_operator policy.to, :>, 0, policy.name
      assert_operator policy.within, :>, 0, policy.name
    end
  end

  test "l'étage base est toujours fail-closed" do
    database_policies = RateLimit::Policies.all.select(&:database?)

    assert database_policies.any?
    assert(database_policies.all?(&:fail_closed?))
  end

  test "les alias historiques de PlaceOrder proviennent du registre (aucun seuil dupliqué)" do
    assert_equal RateLimit::Policies.fetch(:customer_order).within, PlaceOrder::RATE_LIMIT_WINDOW
    assert_equal RateLimit::Policies.fetch(:staff_order).within, PlaceOrder::STAFF_RATE_LIMIT_WINDOW
    assert_equal RateLimit::Policies.fetch(:staff_order).to, PlaceOrder::STAFF_RATE_LIMIT_MAX
  end

  test "within_duration convertit la fenêtre en secondes" do
    assert_equal 3.minutes, RateLimit::Policies.fetch(:admin_login_ip).within_duration
    assert_equal 10.minutes, RateLimit::Policies.fetch(:demo_request_ip).within_duration
    assert_equal 10.minutes, RateLimit::Policies.fetch(:registration_ip).within_duration
  end

  test "les entrées du registre sont gelées et validées à la construction" do
    assert RateLimit::Policies.all.all?(&:frozen?)
    assert_raises(FrozenError) { RateLimit::Policies.fetch(:customer_order).to = 99 }

    base = { name: :test, to: 1, within: 5, storage: :cache, key: :remote_ip,
      fail_mode: :fail_open, response: :json_429 }
    assert_raises(ArgumentError) { RateLimit::Policies::Policy.new(**base, to: 0) }
    assert_raises(ArgumentError) { RateLimit::Policies::Policy.new(**base, within: 0) }
    assert_raises(ArgumentError) { RateLimit::Policies::Policy.new(**base, storage: :memcached) }
    assert_raises(ArgumentError) { RateLimit::Policies::Policy.new(**base, fail_mode: :fail_whatever) }
    assert_raises(ArgumentError) { RateLimit::Policies::Policy.new(**base, response: :xml) }
    assert_raises(ArgumentError) do
      RateLimit::Policies::Policy.new(**base, storage: :database, fail_mode: :fail_open)
    end
    assert_raises(ArgumentError) { RateLimit::Policies::Policy.new(**base, in_flight_limit: 2) }
    assert_raises(ArgumentError) do
      RateLimit::Policies::Policy.new(**base, storage: :database, fail_mode: :fail_closed, in_flight_limit: 0)
    end
  end

  test "chaque appel applicatif à CacheLimiter.new lit sa politique via RateLimit::Policies.fetch" do
    callers = Dir[Rails.root.join("app/**/*.rb")]
      .reject { |path| path.include?("/app/services/rate_limit/") }
      .select { |path| File.read(path).include?("CacheLimiter.new") }

    assert callers.any?, "au moins un contrôleur doit utiliser CacheLimiter"
    callers.each do |path|
      assert_match(/RateLimit::Policies\.fetch\(/, File.read(path),
        "#{path} doit lire sa politique dans le registre")
    end
  end
end
