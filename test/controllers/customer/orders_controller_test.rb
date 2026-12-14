require "test_helper"

class CustomerOrdersControllerTest < ActionDispatch::IntegrationTest
  test "GET /r/:slug/o/:order_id rend le suivi de commande" do
    get "/r/bipcarte/o/42"

    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "main[data-slug=?][data-order-id=?]", "bipcarte", "42"
    assert_select "h1", "Suivi de commande"
    assert_select "title", /Suivi de commande/
  end

  test "l'identifiant de commande est transmis à la vue" do
    get "/r/kebab-du-coin/o/9876"

    assert_response :success
    assert_select "main[data-order-id=?]", "9876"
    assert_select "main[data-slug=?]", "kebab-du-coin"
  end

  test "une route de suivi sans identifiant ne correspond à aucune page" do
    get "/r/bipcarte/o"

    assert_response :not_found
  end
end
