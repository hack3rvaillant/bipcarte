require "test_helper"

# Garde-fou COM-97 : les libellés des écrans d'administration proviennent bien
# des clés fr-FR de config/locales/fr-FR.yml (et pas de chaînes en dur).
# Chaque test surcharge une clé de la locale fr-FR et vérifie que le libellé
# rendu suit la clé, puis restaure la traduction d'origine.
class AdminI18nTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = restaurants(:bipcarte)
    sign_in_as
  end

  def store_fr_fr(key, value)
    keys = key.split(".")
    leaf = keys.pop
    payload = keys.reverse.inject(leaf => value) { |acc, part| { part => acc } }
    I18n.backend.store_translations(:"fr-FR", payload)
  end

  def with_fr_fr_translation(key, value)
    assert I18n.exists?(key, :"fr-FR"), "clé #{key} absente de fr-FR"
    original = I18n.t(key)
    store_fr_fr(key, value)
    yield
  ensure
    store_fr_fr(key, original) unless original.nil?
  end

  test "dashboard : titre, sous-titre et libellés des raccourcis proviennent des clés fr-FR" do
    assert_equal "Admin", I18n.t("bipcarte.admin.dashboard.heading")

    with_fr_fr_translation("bipcarte.admin.dashboard.heading", "Admin SONDE") do
      with_fr_fr_translation("bipcarte.admin.dashboard.subtitle", "%{restaurant} — sous-titre SONDE") do
        with_fr_fr_translation("bipcarte.admin.dashboard.menu_title", "Carte SONDE") do
          get admin_root_path

          assert_response :success
          assert_select "h1", "Admin SONDE"
          assert_select "p.admin-page-subtitle", /sous-titre SONDE/
          assert_select "a.admin-shortcut[href='/admin/menu']", text: /Carte SONDE/
        end
      end
    end

    assert_equal "Admin", I18n.t("bipcarte.admin.dashboard.heading")
  end

  test "formulaire catégorie : libellé et bouton proviennent des clés fr-FR" do
    with_fr_fr_translation("activerecord.attributes.category.name", "Nom SONDE") do
      with_fr_fr_translation("bipcarte.admin.categories.form.create", "Créer la catégorie SONDE") do
        get new_admin_category_path

        assert_response :success
        assert_select "label[for='category_name']", "Nom SONDE"
        assert_select "input[type='submit'][value='Créer la catégorie SONDE']"
      end
    end
  end

  test "formulaire option : libellé de supplément et bouton proviennent des clés fr-FR" do
    category = @restaurant.categories.create!(name: "Burgers")
    item = @restaurant.menu_items.create!(category: category, name: "Burger", price_cents: 900)
    group = item.option_groups.create!(name: "Sauce", min_sel: 0, max_sel: 1)

    with_fr_fr_translation("bipcarte.admin.options.form.price_delta_euros", "Supplément SONDE (€)") do
      with_fr_fr_translation("bipcarte.admin.options.form.create", "Ajouter l'option SONDE") do
        get new_admin_menu_item_option_group_option_path(item, group)

        assert_response :success
        assert_select "label[for='option_price_delta_euros']", text: /Supplément SONDE/
        assert_select "input[type='submit'][value=\"Ajouter l'option SONDE\"]"
      end
    end
  end

  test "tables : titre de page et en-têtes de colonnes proviennent des clés fr-FR" do
    @restaurant.tables.create!(label: "Table 1", active: true)

    with_fr_fr_translation("bipcarte.admin.tables.index.heading", "Tables SONDE") do
      with_fr_fr_translation("bipcarte.admin.tables.index.col_label", "Libellé SONDE") do
        get admin_tables_path

        assert_response :success
        assert_select "h1", "Tables SONDE"
        assert_select "th", "Libellé SONDE"
      end
    end
  end

  test "import : formulaire et état brouillon proviennent des clés fr-FR" do
    with_fr_fr_translation("bipcarte.admin.menu_imports.new.submit", "Analyser ma carte SONDE") do
      get new_admin_menu_import_path

      assert_response :success
      assert_select "button[type='submit']", "Analyser ma carte SONDE"
    end

    menu_import = @restaurant.menu_imports.create!(
      status: "draft",
      draft: { "categories" => [ { "name" => "Kebabs", "items" => [
        { "uid" => "u1", "name" => "Kebab", "description" => "Viande", "price_cents" => 850, "station" => "cuisine" }
      ] } ] }
    )

    with_fr_fr_translation("bipcarte.admin.menu_imports.state.publish", "Publier la carte SONDE") do
      get admin_menu_import_path(menu_import)

      assert_response :success
      assert_select "button", "Publier la carte SONDE"
    end
  end

  test "carte admin : actions Modifier, Marquer épuisé et Remettre en vente proviennent des clés fr-FR" do
    category = @restaurant.categories.create!(name: "Burgers")
    @restaurant.menu_items.create!(category: category, name: "Burger", price_cents: 900, position: 0)
    @restaurant.menu_items.create!(category: category, name: "Burger épuisé", price_cents: 900, position: 1, available: false)

    with_fr_fr_translation("bipcarte.admin.common.edit", "Modifier SONDE") do
      with_fr_fr_translation("bipcarte.admin.menus.show.mark_sold_out", "Marquer épuisé SONDE") do
        with_fr_fr_translation("bipcarte.admin.menus.show.put_back_on_sale", "Remettre en vente SONDE") do
          get admin_menu_path

          assert_response :success
          assert_select "a", "Modifier SONDE"
          assert_select "button", "Marquer épuisé SONDE"
          assert_select "button", "Remettre en vente SONDE"
        end
      end
    end
  end

  test "page Tester : titre, mode d'emploi et accès cuisine proviennent des clés fr-FR" do
    @restaurant.tables.create!(label: "Table 1", active: true)

    with_fr_fr_translation("bipcarte.admin.tester.heading", "Tester SONDE") do
      with_fr_fr_translation("bipcarte.admin.tester.steps.heading", "Étapes SONDE") do
        with_fr_fr_translation("bipcarte.admin.tester.kitchen.open_cta", "Cuisine SONDE") do
          get admin_tester_path

          assert_response :success
          assert_select "h1", "Tester SONDE"
          assert_select "h2#tester-steps-title", "Étapes SONDE"
          assert_select "a[href='/kitchen']", text: /Cuisine SONDE/
        end
      end
    end
  end

  test "session : titre, libellés et bouton de connexion proviennent des clés fr-FR" do
    with_fr_fr_translation("bipcarte.admin.sessions.new.heading", "Connexion SONDE") do
      with_fr_fr_translation("bipcarte.admin.sessions.new.submit", "Se connecter SONDE") do
        with_fr_fr_translation("bipcarte.admin.sessions.new.subtitle", "Sous-titre SONDE") do
          with_fr_fr_translation("bipcarte.admin.sessions.new.contact_hint", "Aide SONDE") do
            with_fr_fr_translation("bipcarte.admin.sessions.new.submitting", "Envoi SONDE") do
              with_fr_fr_translation("bipcarte.ui.password_visibility.show", "Voir SONDE") do
                get admin_login_path

                assert_response :success
                assert_select "h1", "Connexion SONDE"
                assert_select "p.text-ink-soft", text: "Sous-titre SONDE"
                assert_select "button[type='submit']", text: "Se connecter SONDE"
                assert_select "form[data-controller='submit-state'][data-submit-state-label-value='Envoi SONDE']"
                assert_select "button[type='button']", text: "Voir SONDE"
                assert_select "p", text: "Aide SONDE"
              end
            end
          end
        end
      end
    end
  end

  test "rate-limited : titre, message et bouton proviennent des clés fr-FR" do
    10.times do |i|
      post admin_login_path, params: { email_address: "i18n#{i}@bipcarte.fr", password: "mauvais-password" }
    end

    with_fr_fr_translation("bipcarte.admin.sessions.rate_limited.subtitle", "Sous-titre SONDE") do
      with_fr_fr_translation("bipcarte.admin.sessions.rate_limited.message", "Message SONDE") do
        with_fr_fr_translation("bipcarte.admin.sessions.rate_limited.retry", "Réessayer SONDE") do
          post admin_login_path, params: { email_address: "i18n-final@bipcarte.fr", password: "mauvais-password" }

          assert_response :too_many_requests
          assert_select "p.text-ink-soft", text: "Sous-titre SONDE"
          assert_select "div[role='alert']", text: /Message SONDE/
          assert_select "a[href='#{admin_login_path}']", text: "Réessayer SONDE"
        end
      end
    end
  end
end
