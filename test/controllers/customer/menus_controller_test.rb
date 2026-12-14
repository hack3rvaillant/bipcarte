require "test_helper"

class CustomerMenusControllerTest < ActionDispatch::IntegrationTest
  test "GET /r/:slug/t/:token rend la carte avec le slug et le token de la table" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "main[data-slug=?][data-token=?]", "bipcarte", "table-12-abc123"
    assert_select "h1", "Carte"
    assert_select "title", /Carte/
  end

  test "le token de table est transmis tel quel à la vue" do
    token = "AbC-_123xyz456789012345"
    get "/r/kebab-du-coin/t/#{token}"

    assert_response :success
    assert_select "main[data-token=?]", token
    assert_select "main[data-slug=?]", "kebab-du-coin"
  end

  test "une route sans token ne correspond à aucune page de carte" do
    get "/r/bipcarte/t"

    assert_response :not_found
  end
end
