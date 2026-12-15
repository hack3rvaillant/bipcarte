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
    locales_avant = I18n.available_locales
    I18n.available_locales = [ :"fr-FR", :en ]
    begin
      get "/?locale=en"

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
