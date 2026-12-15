require "components/component_test_case"

module Admin
  class MenuImportStateComponentTest < ComponentTestCase
    setup do
      @restaurant = restaurants(:bipcarte)
    end

    def build_import(status:, draft: {}, error_message: nil)
      MenuImport.create!(restaurant: @restaurant, status: status, draft: draft, error_message: error_message)
    end

    test "pending : affiche l'attente avec le repli polling, le squelette et le fichier" do
      menu_import = build_import(status: "pending")
      menu_import.file.attach(io: File.open(file_fixture("plat.jpg")), filename: "carte-printemps.jpg",
                              content_type: "image/jpeg")

      render_inline(MenuImportStateComponent.new(menu_import: menu_import))

      assert_selector "div[data-controller='status-poll'][data-status-poll-interval-value='3000']" \
                      "[data-status-poll-url-value='/admin/menu/imports/#{menu_import.id}']"
      assert_selector "[role='status']", text: /Analyse de votre carte en cours/
      assert_selector ".bip-skeleton", minimum: 1
      assert_text "« carte-printemps.jpg »"
    end

    test "pending : ne mentionne pas de fichier quand il n'y en a pas" do
      menu_import = build_import(status: "pending")

      render_inline(MenuImportStateComponent.new(menu_import: menu_import))

      assert_no_text "Fichier en cours d'analyse"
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
      assert_selector "a[href='/admin/menu'].bg-primary", text: "Saisir ma carte manuellement"
      assert_selector "a[href='/admin/menu/imports/new'].bg-bg", text: "Importer un autre fichier"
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
      assert_selector "form[action='/admin/menu/imports/#{menu_import.id}']#menu_import_draft_form"
      assert_selector "form[data-controller='menu-import']"
      assert_selector "input[name='menu_import[categories][0][name]'][value='Kebabs']"
      assert_selector "input[name='menu_import[categories][0][items][0][name]'][value='Kebab classique']"
      assert_selector "input[name='menu_import[categories][0][items][0][price_euros]'][value='8,50']"
      assert_selector "input[type='hidden'][name='menu_import[categories][0][items][0][uid]'][value='u1']", visible: :all
      assert_selector "input[name='menu_import[categories][0][items][1][name]']"
      assert_selector "button[type='button'][data-action='menu-import#addRow']" \
                      "[aria-controls='menu_import_categories_0_items']", text: "Ajouter un plat"
      assert_selector "div#menu_import_categories_0_items[data-menu-import-target='rows']"
      assert_selector "form[action='/admin/menu/imports/#{menu_import.id}/publish'] button.bg-primary",
                      text: "Publier la carte"
      assert_selector "form[action='/admin/menu/imports/#{menu_import.id}/abandon']"
      assert_selector "button[type='submit'][form='menu_import_draft_form'].bg-bg",
                      text: "Enregistrer le brouillon"
      assert_selector "template[data-menu-import-target='template']", visible: :all
      assert_text "1 plat dans 1 catégorie"
      assert_text "Brouillon — non publié"
    end

    test "draft : aucun formulaire niché (publier et abandonner sont hors du formulaire brouillon)" do
      draft = { "categories" => [ { "name" => "Kebabs", "items" => [
        { "uid" => "u1", "name" => "Kebab classique", "description" => "Viande", "price_cents" => 850,
          "station" => "cuisine" }
      ] } ] }
      menu_import = build_import(status: "draft", draft: draft)

      render_inline(MenuImportStateComponent.new(menu_import: menu_import))

      assert_no_selector "form form"
      assert_selector "#menu_import_announcement.sr-only[role='status'][aria-live='polite']",
                      text: "Brouillon prêt à relire."
      assert_selector "form#menu_import_draft_form"
      assert_selector "button[type='submit'][form='menu_import_draft_form']",
                      text: "Enregistrer le brouillon"
      assert_no_selector "form#menu_import_draft_form button[form='menu_import_draft_form']"
      assert_no_selector "form#menu_import_draft_form form[action='/admin/menu/imports/#{menu_import.id}/publish']"
      assert_no_selector "form#menu_import_draft_form form[action='/admin/menu/imports/#{menu_import.id}/abandon']"
      assert_equal [
        "/admin/menu/imports/#{menu_import.id}",
        "/admin/menu/imports/#{menu_import.id}/publish",
        "/admin/menu/imports/#{menu_import.id}/abandon"
      ], page.native.css("form").map { |form| form["action"] }
    end

    test "draft : surligne en ambre les plats dont le nom ou le prix manque" do
      draft = { "categories" => [ { "name" => "Kebabs", "items" => [
        { "uid" => "u1", "name" => "Kebab classique", "description" => "Viande", "price_cents" => 850,
          "station" => "cuisine" },
        { "uid" => "u2", "name" => "Plat sans prix", "description" => "", "price_cents" => nil,
          "station" => "cuisine" }
      ] } ] }
      menu_import = build_import(status: "draft", draft: draft)

      render_inline(MenuImportStateComponent.new(menu_import: menu_import))

      assert_selector "input[name='menu_import[categories][0][items][1][price_euros]'][class*='border-warning']"
      assert_selector "input[name='menu_import[categories][0][items][0][name]']:not([class*='border-warning'])"
      assert_text "À vérifier : prix manquant ou illisible."
      assert_text "Les champs surlignés en ambre sont à vérifier"
    end

    test "draft vide : affiche un état vide et aucun formulaire de publication" do
      menu_import = build_import(status: "draft", draft: {})

      render_inline(MenuImportStateComponent.new(menu_import: menu_import))

      assert_selector "h2", text: "Relire et corriger le brouillon"
      assert_selector "p", text: "Le brouillon ne contient aucune catégorie"
      assert_selector "a[href='/admin/menu']", text: "Saisir ma carte manuellement"
      assert_selector "a[href='/admin/menu/imports/new']", text: "Importer un autre fichier"
      assert_selector "form[action='/admin/menu/imports/#{menu_import.id}/abandon']"
      assert_no_selector "form[action='/admin/menu/imports/#{menu_import.id}/publish']"
      assert_no_selector "form[data-controller='menu-import']"
    end

    test "abandoned : affiche le statut et le lien de réimport" do
      menu_import = build_import(status: "abandoned")

      render_inline(MenuImportStateComponent.new(menu_import: menu_import))

      assert_selector "[role='status']", text: "Cet import a été abandonné : votre carte n'a pas été modifiée."
      assert_selector "a[href='/admin/menu/imports/new']", text: "Importer un autre fichier"
    end

    test "published : affiche le statut et le lien vers la carte" do
      menu_import = build_import(status: "published")

      render_inline(MenuImportStateComponent.new(menu_import: menu_import))

      assert_selector "[role='status']", text: "Cet import a été publié dans votre carte."
      assert_selector "a[href='/admin/menu']", text: "Voir la carte"
    end
  end
end
