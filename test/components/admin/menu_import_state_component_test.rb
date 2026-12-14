require "components/component_test_case"

module Admin
  class MenuImportStateComponentTest < ComponentTestCase
    setup do
      @restaurant = restaurants(:bipcarte)
    end

    def build_import(status:, draft: {}, error_message: nil)
      MenuImport.create!(restaurant: @restaurant, status: status, draft: draft, error_message: error_message)
    end

    test "pending : affiche l'attente avec le repli polling" do
      menu_import = build_import(status: "pending")

      render_inline(MenuImportStateComponent.new(menu_import: menu_import))

      assert_selector "div[data-controller='status-poll'][data-status-poll-interval-value='3000']" \
                      "[data-status-poll-url-value='/admin/menu/imports/#{menu_import.id}']"
      assert_selector "p[role='status']", text: /Analyse de votre carte en cours/
    end

    test "processing : affiche aussi l'attente" do
      menu_import = build_import(status: "processing")

      render_inline(MenuImportStateComponent.new(menu_import: menu_import))

      assert_selector "div[data-controller='status-poll']"
    end

    test "failed : affiche l'erreur, le message par défaut et les liens de repli" do
      menu_import = build_import(status: "failed")

      render_inline(MenuImportStateComponent.new(menu_import: menu_import))

      assert_selector "div[role='alert'] p", text: "L'extraction automatique a échoué."
      assert_selector "div[role='alert'] p", text: "Saisissez votre carte manuellement."
      assert_selector "a[href='/admin/menu']", text: "Saisir ma carte manuellement"
      assert_selector "a[href='/admin/menu/imports/new']", text: "Importer un autre fichier"
    end

    test "failed : affiche le message d'erreur et le fichier conservé" do
      menu_import = build_import(status: "failed", error_message: "Format illisible.")
      menu_import.file.attach(io: File.open(file_fixture("plat.jpg")), filename: "ma-carte.jpg",
                              content_type: "image/jpeg")

      render_inline(MenuImportStateComponent.new(menu_import: menu_import))

      assert_selector "div[role='alert'] p", text: "Format illisible."
      assert_selector "div[role='alert'] p", text: "Votre fichier « ma-carte.jpg » est conservé."
    end

    test "draft : affiche le brouillon éditable, les lignes vides et les actions publier/abandonner" do
      draft = { "categories" => [ { "name" => "Kebabs", "items" => [
        { "uid" => "u1", "name" => "Kebab classique", "description" => "Viande", "price_cents" => 850,
          "station" => "cuisine" }
      ] } ] }
      menu_import = build_import(status: "draft", draft: draft)

      render_inline(MenuImportStateComponent.new(menu_import: menu_import))

      assert_selector "h2", text: "Relire et corriger le brouillon"
      assert_selector "form[action='/admin/menu/imports/#{menu_import.id}']"
      assert_selector "form[data-controller='menu-import']"
      assert_selector "input[name='menu_import[categories][0][name]'][value='Kebabs']"
      assert_selector "input[name='menu_import[categories][0][items][0][name]'][value='Kebab classique']"
      assert_selector "input[name='menu_import[categories][0][items][0][price_euros]'][value='8,50']"
      assert_selector "input[type='hidden'][name='menu_import[categories][0][items][0][uid]'][value='u1']", visible: :all
      assert_selector "input[name='menu_import[categories][0][items][1][name]']"
      assert_selector "button[type='button'][data-action='menu-import#addRow']", text: "Ajouter un plat"
      assert_selector "form[action='/admin/menu/imports/#{menu_import.id}/publish']"
      assert_selector "form[action='/admin/menu/imports/#{menu_import.id}/abandon']"
      assert_selector "template[data-menu-import-target='template']", visible: :all
    end

    test "abandoned : affiche le statut et le lien de réimport" do
      menu_import = build_import(status: "abandoned")

      render_inline(MenuImportStateComponent.new(menu_import: menu_import))

      assert_selector "p[role='status']", text: "Cet import a été abandonné : votre carte n'a pas été modifiée."
      assert_selector "a[href='/admin/menu/imports/new']", text: "Importer un autre fichier"
    end

    test "published : affiche le statut et le lien vers la carte" do
      menu_import = build_import(status: "published")

      render_inline(MenuImportStateComponent.new(menu_import: menu_import))

      assert_selector "p[role='status']", text: "Cet import a été publié dans votre carte."
      assert_selector "a[href='/admin/menu']", text: "Voir la carte"
    end
  end
end
