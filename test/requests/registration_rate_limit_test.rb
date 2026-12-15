require "test_helper"

class RegistrationRateLimitTest < ActionDispatch::IntegrationTest
  def post_registration(ip: "203.0.113.10", **overrides)
    params = {
      registration: {
        restaurant_name: "Kebab du Coin",
        email_address: "gerant@example.com",
        password: "password123",
        password_confirmation: "password123"
      }.merge(overrides)
    }
    post "/inscription", params: params, env: { "REMOTE_ADDR" => ip }
  end

  test "5 POST admis puis le 6e répond 429 HTML avec Retry-After" do
    5.times { post_registration(restaurant_name: "") }
    assert_response :unprocessable_entity

    assert_no_difference [ "Restaurant.count", "User.count" ] do
      post_registration
    end

    assert_response :too_many_requests
    assert_retry_after_header(within: 600)
    assert_select "h1", "Trop de tentatives d'inscription"
  end

  test "GET /inscription n'est pas compté par la limite" do
    10.times do
      get "/inscription"
      assert_response :success
    end

    assert_difference -> { Restaurant.count } => 1, -> { User.count } => 1 do
      post_registration
    end
    assert_response :see_other
  end

  test "isolation par IP : une autre IP garde son propre compteur" do
    5.times { post_registration(restaurant_name: "", ip: "203.0.113.10") }
    post_registration(restaurant_name: "", ip: "203.0.113.10")
    assert_response :too_many_requests

    assert_difference -> { Restaurant.count } => 1 do
      post_registration(ip: "203.0.113.20")
    end
    assert_response :see_other
  end

  test "la fenêtre expire après 10 minutes" do
    5.times { post_registration(restaurant_name: "") }
    post_registration(restaurant_name: "")
    assert_response :too_many_requests

    travel 10.minutes + 1.second do
      assert_difference -> { Restaurant.count } => 1 do
        post_registration
      end
      assert_response :see_other
    end
  end

  test "store indisponible : fail_open, inscription traitée + log structuré sans PII" do
    logs = capture_rate_limit_logs do
      with_unavailable_cache_store do
        assert_difference -> { Restaurant.count } => 1, -> { User.count } => 1 do
          post_registration(ip: "203.0.113.77")
        end
      end
    end

    assert_response :see_other
    assert_redirected_to "/admin/onboarding"

    entry = logs.find { |log| log["event"] == "rate_limit.store_unavailable" }
    assert entry, "log rate_limit.store_unavailable attendu"
    assert_equal "registration_ip", entry["policy"]
    assert_equal "fail_open", entry["decision"]
    assert_not_includes logs.to_json, "203.0.113.77"
  end
end
