require "test_helper"

class I18nLocaleTest < ActionDispatch::IntegrationTest
  test "une requête répond en fr-FR et l'annonce dans Content-Language" do
    get "/"

    assert_response :success
    assert_equal "fr-FR", response.headers["Content-Language"]
    assert_select "html[lang='fr-FR']", 1
  end

  test "un paramètre locale inconnu (en) est ignoré : la réponse reste en fr-FR" do
    get "/?locale=en"

    assert_response :success
    assert_equal "fr-FR", response.headers["Content-Language"]
    assert_select "html[lang='fr-FR']", 1
  end

  test "un paramètre locale disponible (fr-FR) est accepté" do
    get "/?locale=fr-FR"

    assert_response :success
    assert_equal "fr-FR", response.headers["Content-Language"]
  end

  test "la locale de la requête ne fuit pas hors de la requête" do
    # Réponse JSON sans vue (aucune clé de traduction à fournir pour la locale factice) :
    # on ne teste ici que la durée de vie de la locale dans la requête.
    table = restaurants(:bipcarte).tables.create!(label: "Table 1", token: "table-locale-abc123", active: true)
    locales_avant = I18n.available_locales
    I18n.available_locales = [ :"fr-FR", :en ]
    begin
      get customer_menu_availability_path(slug: restaurants(:bipcarte).slug, token: table.token), params: { locale: "en" }

      assert_response :success
      assert_equal "en", response.headers["Content-Language"]
    ensure
      I18n.available_locales = locales_avant
    end

    assert_equal :"fr-FR", I18n.locale
  end

  test "les pages protégées répondent aussi en fr-FR" do
    sign_in_as

    get admin_menu_path

    assert_response :success
    assert_equal "fr-FR", response.headers["Content-Language"]
    assert_select "html[lang='fr-FR']", 1
  end
end
