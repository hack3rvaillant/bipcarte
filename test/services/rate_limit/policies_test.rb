require "test_helper"

class RateLimitPoliciesTest < ActiveSupport::TestCase
  test "le registre déclare les 4 surfaces existantes avec leur seuil, fenêtre, clé et stockage" do
    expected = {
      customer_order: { to: 1, within: 5, storage: :database, key: :table_id, fail_mode: :fail_closed, response: :json_429 },
      staff_order: { to: 30, within: 60, storage: :database, key: :restaurant_id, fail_mode: :fail_closed, response: :html_429 },
      admin_login_ip: { to: 10, within: 180, storage: :cache, key: :remote_ip, fail_mode: :fail_closed, response: :html_429 },
      demo_request_ip: { to: 5, within: 600, storage: :cache, key: :remote_ip, fail_mode: :fail_open, response: :redirect_alert }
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
    assert_equal %i[customer_order staff_order admin_login_ip demo_request_ip].sort, RateLimit::Policies.names.sort
    assert_equal 4, RateLimit::Policies.all.size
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
  end
end
