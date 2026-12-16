require "test_helper"

class StagingProtectionTest < ActionDispatch::IntegrationTest
  DEMO_PARAMS = {
    demo_request: {
      restaurant_name: "Kebab du Coin",
      city: "Saint-Médard-en-Jalles",
      contact: "06 12 34 56 78",
      message: "",
      consent: "1"
    }
  }.freeze

  test "admin is reachable without Basic on staging and redirects to the login (noindex)" do
    with_staging_env do
      get "/admin"
      assert_response :redirect
      assert_redirected_to "/admin/login"
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]
    end
  end

  test "root is public on staging and still noindex" do
    with_staging_env do
      get "/"
      assert_response :success
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]
    end
  end

  test "legal pages are public on staging and still noindex" do
    with_staging_env do
      get "/mentions-legales"
      assert_response :success
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]

      get "/cgu"
      assert_response :success
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]
    end
  end

  test "demo form submission is public on staging" do
    with_staging_env do
      assert_difference -> { DemoRequest.count }, 1 do
        post "/demo_requests", params: DEMO_PARAMS
      end
      assert_response :see_other
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]
    end
  end

  test "protected areas still require basic auth on staging" do
    with_staging_env do
      %w[/display /staff /styleguide].each do |path|
        get path
        assert_response :unauthorized, "#{path} devrait rester protégé par Basic"
        assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]
      end
    end
  end

  test "le tunnel self-service est accessible sans Basic sur staging, avec noindex" do
    with_staging_env do
      get "/inscription"
      assert_response :success
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]

      get "/inscription/"
      assert_response :success
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]

      get "/admin/login"
      assert_response :success
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]

      get "/admin/onboarding"
      assert_response :redirect
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]

      get "/kitchen"
      assert_response :redirect
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]

      get "/r/x/t/y"
      assert_response :not_found
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]
    end
  end

  test "root is reachable with valid staging credentials" do
    with_staging_env do
      get "/", headers: { "Authorization" => "Basic #{Base64.strict_encode64('staging:secret-test')}" }
      assert_response :success
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]
    end
  end

  test "a protected area passes Basic auth with valid staging credentials" do
    with_staging_env do
      get "/admin", headers: { "Authorization" => "Basic #{Base64.strict_encode64('staging:secret-test')}" }
      assert_response :redirect
      assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]
    end
  end

  test "healthcheck stays public when staging protection is enabled" do
    with_staging_env do
      get "/up"
      assert_response :success
    end
  end

  test "no protection outside staging" do
    sign_in_as
    get "/admin"
    assert_response :success
    assert_nil response.headers["X-Robots-Tag"]
  end

  private
    def with_staging_env
      previous = ENV.to_h.slice("STAGING_PROTECTED", "STAGING_BASIC_AUTH_USER", "STAGING_BASIC_AUTH_PASSWORD")
      ENV["STAGING_PROTECTED"] = "true"
      ENV["STAGING_BASIC_AUTH_USER"] = "staging"
      ENV["STAGING_BASIC_AUTH_PASSWORD"] = "secret-test"
      yield
    ensure
      %w[STAGING_PROTECTED STAGING_BASIC_AUTH_USER STAGING_BASIC_AUTH_PASSWORD].each do |key|
        previous.key?(key) ? ENV[key] = previous[key] : ENV.delete(key)
      end
    end
end
