require "test_helper"

class PwaTest < ActionDispatch::IntegrationTest
  test "le manifeste PWA est servi en JSON" do
    get "/manifest.json"

    assert_response :success
    assert_equal "application/json", response.media_type
    manifest = JSON.parse(response.body)
    assert_equal "Bipcarte", manifest["name"]
    assert manifest["start_url"].present?
  end

  test "le service worker est servi en JavaScript" do
    get "/service-worker"

    assert_response :success
    assert_match(/javascript/, response.media_type)
    assert_includes response.body, "self.addEventListener"
  end
end
