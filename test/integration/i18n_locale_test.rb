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
    # Stub ciblé de la seule lecture faite par ApplicationController#requested_locale :
    # aucune mutation globale de I18n.available_locales n'est effectuée.
    table = restaurants(:bipcarte).tables.create!(label: "Table 1", token: "table-locale-abc123", active: true)
    with_available_locales([ :"fr-FR", :en ]) do
      get customer_menu_availability_path(slug: restaurants(:bipcarte).slug, token: table.token), params: { locale: "en" }

      assert_response :success
      assert_equal "en", response.headers["Content-Language"]
      assert_equal :"fr-FR", I18n.locale
    end

    assert_equal :"fr-FR", I18n.locale
    assert_equal [ :"fr-FR" ], I18n.available_locales
  end

  test "les pages protégées répondent aussi en fr-FR" do
    sign_in_as

    get admin_menu_path

    assert_response :success
    assert_equal "fr-FR", response.headers["Content-Language"]
    assert_select "html[lang='fr-FR']", 1
  end

  private
    # Stubs ciblés des lectures de I18n impliquées : requested_locale lit
    # I18n.available_locales, et la validation de I18n.with_locale passe par
    # I18n.enforce_available_locales! (désactivé le temps du test pour simuler
    # une seconde locale déclarée). Aucune mutation globale de
    # I18n.available_locales= ni de la configuration n'est effectuée.
    # Minitest 6 n'embarque plus minitest/mock, d'où ce remplacement temporaire
    # de méthode suivi d'une restauration systématique.
    def with_available_locales(locales)
      with_singleton_method(I18n, :available_locales, locales) do
        with_singleton_method(I18n, :enforce_available_locales!, nil) do
          yield
        end
      end
    end

    def with_singleton_method(object, method_name, value)
      singleton = object.singleton_class
      original_name = :"__bipcarte_original_#{method_name}"
      singleton.alias_method original_name, method_name
      singleton.define_method(method_name) { |*_args| value }
      yield
    ensure
      singleton.alias_method method_name, original_name
      singleton.remove_method original_name
    end
end
