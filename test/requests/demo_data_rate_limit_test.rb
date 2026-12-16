require "test_helper"

# Matrice §5 (T2 / COM-129) : 10 POST / 60 min / restaurant, cache, fail-open
# journalisé, 429 HTML + Retry-After, isolation par restaurant, expiration de
# fenêtre.
class DemoDataRateLimitTest < ActionDispatch::IntegrationTest
  include ActiveSupport::Testing::TimeHelpers

  POLICY = RateLimit::Policies.fetch(:demo_data)

  setup do
    @restaurant = restaurants(:bipcarte)
    @other_restaurant = Restaurant.create!(name: "Autre Resto", slug: "autre-resto-rl-#{SecureRandom.hex(4)}")
    @other_user = User.create!(
      email_address: "autre-rl-#{SecureRandom.hex(4)}@bipcarte.fr",
      password: "password123", password_confirmation: "password123",
      restaurant: @other_restaurant
    )
  end

  test "10 POST admis, le 11e renvoie 429 HTML + Retry-After sans créer de données" do
    sign_in_as

    10.times do
      post admin_demo_data_path
      assert_response :redirect
    end

    logs = capture_rate_limit_logs do
      assert_no_difference [ "Category.count", "MenuItem.count", "Table.count" ] do
        post admin_demo_data_path
      end
    end

    assert_response :too_many_requests
    assert_retry_after_header(within: POLICY.within)
    assert_select "h1", "Trop de requêtes"
    assert_select "p", text: /10 injections du jeu de démo/

    rejected = logs.find { |entry| entry["event"] == "rate_limit.rejected" }
    assert rejected, "log rate_limit.rejected attendu"
    assert_equal "demo_data", rejected["policy"]
    assert_equal 10, rejected["to"]
    assert_equal 3600, rejected["within"]
    assert_equal RateLimit::Log.key_hash(@restaurant.id), rejected["key_hash"]
    refute rejected.key?("key"), "la clé brute ne doit jamais être journalisée"
  end

  test "isolation entre restaurants : un autre restaurant garde son propre compteur" do
    sign_in_as

    10.times { post admin_demo_data_path }
    post admin_demo_data_path
    assert_response :too_many_requests

    sign_in_as(@other_user)
    assert_difference -> { @other_restaurant.categories.count } => 4 do
      post admin_demo_data_path
    end
    assert_redirected_to admin_onboarding_path
  end

  test "store indisponible : fail_open, données injectées + log structuré sans PII" do
    sign_in_as

    logs = capture_rate_limit_logs do
      with_unavailable_cache_store do
        assert_difference -> { @restaurant.categories.count } => 4 do
          post admin_demo_data_path
        end
      end
    end

    assert_redirected_to admin_onboarding_path

    entry = logs.find { |log| log["event"] == "rate_limit.store_unavailable" && log["policy"] == "demo_data" }
    assert entry, "log rate_limit.store_unavailable attendu pour demo_data"
    assert_equal "fail_open", entry["decision"]
    assert_not_includes logs.to_json, @restaurant.id.to_s
  end

  test "la fenêtre expire après 60 minutes" do
    sign_in_as

    10.times { post admin_demo_data_path }
    post admin_demo_data_path
    assert_response :too_many_requests

    travel 60.minutes + 1.second do
      post admin_demo_data_path
      assert_response :redirect
    end
  end
end
