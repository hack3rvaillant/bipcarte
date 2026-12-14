require "test_helper"

class DisplayControllerTest < ActionDispatch::IntegrationTest
  test "GET /display rend l'écran d'appel des commandes prêtes" do
    get "/display"

    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "h1", "Commandes prêtes"
    assert_select "title", /Commandes prêtes/
  end
end
