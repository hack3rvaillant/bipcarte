require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  test "GET / affiche la landing Bipcarte" do
    get "/"

    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "h1", "Vos clients commandent depuis leur table. Vous les appelez quand c'est prêt."
    assert_select "title", "Bipcarte — Commande à table par QR code, sans borne ni app"
    assert_includes response.body, "Commandez, on vous appelle."
  end
end
