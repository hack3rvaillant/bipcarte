require "test_helper"

class KitchenControllerTest < ActionDispatch::IntegrationTest
  test "GET /kitchen rend l'écran cuisine une fois connecté" do
    sign_in_as

    get "/kitchen"

    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "h1", "Cuisine"
    assert_select "title", /Cuisine/
  end
end
