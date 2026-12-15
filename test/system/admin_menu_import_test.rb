require "application_system_test_case"

class AdminMenuImportTest < ApplicationSystemTestCase
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  StubClient = Struct.new(:handler, :calls, keyword_init: true) do
    def configured?
      true
    end

    def extract(blob:)
      self.calls << blob
      handler.call
    end
  end

  setup do
    @restaurant = restaurants(:bipcarte)
    @client = StubClient.new(calls: [], handler: -> { draft_payload })
    MenuImportVision.client = @client
  end

  teardown do
    MenuImportVision.client = nil
  end

  # Exécute les jobs d'import en file, retries avec backoff compris (time travel),
  # et s'arrête dès qu'il n'en reste plus.
  def drain_import_jobs
    5.times do
      perform_enqueued_jobs only: MenuImportJob
      break if enqueued_jobs.none? { |job| job[:job] == MenuImportJob }

      travel 1.hour
    end
  end

  def draft_payload
    {
      "categories" => [
        { "name" => "Kebabs", "items" => [
          { "name" => "Kebab du jour", "description" => "Viande de dinde, crudités", "price_cents" => 850, "station" => "cuisine" }
        ] }
      ]
    }
  end

  def draft_import
    @restaurant.menu_imports.create!(status: "draft", draft: draft_payload)
  end

  test "le gérant importe une photo, corrige le prix, publie et voit le plat sur la carte client" do
    table = @restaurant.tables.create!(label: "Table 1")
    ui_sign_in_as_admin
    click_link "Carte"
    click_link "Importer ma carte (photo ou PDF)"
    assert_current_path "/admin/menu/imports/new"

    attach_file "Photo ou PDF de la carte", Rails.root.join("test/fixtures/files/plat.jpg")
    click_button "Analyser ma carte"

    assert_text "Analyse de votre carte en cours"
    drain_import_jobs
    visit current_path
    assert_text "Relire et corriger le brouillon"
    assert_field "menu_import_categories_0_items_0_name", with: "Kebab du jour"

    fill_in "menu_import_categories_0_items_0_price_euros", with: "9,50"
    click_button "Enregistrer le brouillon"
    assert_text "Brouillon enregistré."
    assert_current_path "/admin/menu/imports/#{MenuImport.last.id}"
    assert MenuImport.last.draft?, "enregistrer le brouillon ne doit jamais publier"
    assert_equal 950, MenuImport.last.draft["categories"][0]["items"][0]["price_cents"]

    click_button "Publier la carte"
    assert_current_path "/admin/menu"
    assert_text "Carte publiée"
    plat = @restaurant.menu_items.find_by!(name: "Kebab du jour")
    assert_equal 950, plat.price_cents
    assert_selector "#menu_item_#{plat.id}", text: "Kebab du jour"

    visit "/r/#{@restaurant.slug}/t/#{table.token}"
    assert_text "Kebab du jour"
    assert_text "9,50"
  end

  test "scénario timeout : message d'erreur clair et accès à la saisie manuelle" do
    @client.handler = -> { raise MenuImportVision::TimeoutError, "Délai d'extraction dépassé." }
    ui_sign_in_as_admin
    visit "/admin/menu/imports/new"

    attach_file "Photo ou PDF de la carte", Rails.root.join("test/fixtures/files/plat.pdf")
    click_button "Analyser ma carte"

    drain_import_jobs
    visit current_path

    assert_text "L'extraction automatique a échoué"
    assert_text "momentanément indisponible"
    assert_no_difference -> { @restaurant.menu_items.count } do
      click_link "Saisir ma carte manuellement"
      assert_current_path "/admin/menu"
    end
    assert_equal 1, @restaurant.menu_imports.count, "l'échec ne crée aucun doublon d'import"
  end

  test "la barre d'actions publie le brouillon (POST publish) et ajoute le plat à la carte" do
    ui_sign_in_as_admin
    import = draft_import
    visit admin_menu_import_path(import)

    click_button "Publier la carte"

    assert_current_path "/admin/menu"
    assert_text "Carte publiée"
    assert import.reload.published?
    assert @restaurant.menu_items.exists?(name: "Kebab du jour")
  end

  test "la barre d'actions abandonne le brouillon (POST abandon) sans modifier la carte" do
    ui_sign_in_as_admin
    import = draft_import
    visit admin_menu_import_path(import)

    assert_no_difference -> { @restaurant.menu_items.count } do
      click_button "Abandonner"
    end

    assert_current_path "/admin/menu"
    assert_text "Import abandonné"
    assert import.reload.abandoned?
    assert_not @restaurant.menu_items.exists?(name: "Kebab du jour")
  end

  test "abandonner un brouillon ne modifie pas la carte en cours" do
    category = @restaurant.categories.create!(name: "Existante", position: 0)
    @restaurant.menu_items.create!(category: category, name: "Plat existant", price_cents: 700)
    ui_sign_in_as_admin
    visit "/admin/menu/imports/new"
    attach_file "Photo ou PDF de la carte", Rails.root.join("test/fixtures/files/plat.jpg")
    click_button "Analyser ma carte"
    drain_import_jobs
    visit current_path

    assert_no_difference -> { @restaurant.menu_items.count } do
      click_button "Abandonner"
    end
    assert_current_path "/admin/menu"
    assert_text "Import abandonné"
    assert_not @restaurant.menu_items.exists?(name: "Kebab du jour")
  end
end
