require "test_helper"

class AdminMenuImportsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @restaurant = restaurants(:bipcarte)
    @other_restaurant = Restaurant.create!(name: "Autre Resto", slug: "autre-resto")
  end

  def upload(path, content_type:, filename: File.basename(path))
    Rack::Test::UploadedFile.new(path, content_type, original_filename: filename)
  end

  def jpeg_upload
    upload(file_fixture("plat.jpg"), content_type: "image/jpeg", filename: "carte.jpg")
  end

  def pdf_upload
    upload(file_fixture("plat.pdf"), content_type: "application/pdf", filename: "carte.pdf")
  end

  def draft_import(restaurant: @restaurant, status: "draft", draft: default_draft)
    import = restaurant.menu_imports.create!(status: status, draft: draft)
    import.file.attach(io: File.open(file_fixture("plat.jpg")), filename: "carte.jpg", content_type: "image/jpeg")
    import
  end

  def default_draft
    {
      "categories" => [
        { "name" => "Kebabs", "items" => [
          { "uid" => "u1", "name" => "Kebab classique", "description" => "Viande", "price_cents" => 850,
            "station" => "cuisine", "options" => [
              { "name" => "Sauce", "required" => true, "min_sel" => 1, "max_sel" => 1,
                "options" => [ { "name" => "Blanche", "price_delta_cents" => 0 } ] }
            ] }
        ] }
      ]
    }
  end

  test "sans session, toutes les actions d'import renvoient vers le login" do
    import = draft_import

    get new_admin_menu_import_path
    assert_redirected_to "/admin/login"

    post admin_menu_imports_path, params: { file: jpeg_upload }
    assert_redirected_to "/admin/login"

    get admin_menu_import_path(import)
    assert_redirected_to "/admin/login"

    patch admin_menu_import_path(import), params: { menu_import: { categories: {} } }
    assert_redirected_to "/admin/login"

    post publish_admin_menu_import_path(import)
    assert_redirected_to "/admin/login"

    post abandon_admin_menu_import_path(import)
    assert_redirected_to "/admin/login"

    assert_equal 1, MenuImport.count
  end

  test "GET /admin/menu/imports/new affiche le formulaire d'upload" do
    sign_in_as
    get new_admin_menu_import_path
    assert_response :success
    assert_select "form[action='#{admin_menu_imports_path}'][enctype='multipart/form-data']"
    assert_select "input[type=file][name=file]"
    assert_select "[data-controller='upload-dropzone']"
    assert_select "[data-upload-dropzone-target='name'][role='status'][aria-live='polite']"
    assert_select "label[for='file']", text: "Photo ou PDF de la carte"
    assert_select "button[type='submit'].bg-primary", text: "Analyser ma carte"
    assert_select "li", text: /HEIC.*JPEG/
  end

  test "upload JPEG valide ⇒ import pending créé, fichier attaché, job enfilé" do
    sign_in_as

    assert_difference -> { @restaurant.menu_imports.count } => 1 do
      assert_enqueued_with(job: MenuImportJob) do
        post admin_menu_imports_path, params: { file: jpeg_upload }
      end
    end

    import = @restaurant.menu_imports.last
    assert_redirected_to admin_menu_import_path(import)
    assert import.pending?
    assert import.file.attached?
    assert_equal "image/jpeg", import.file.blob.content_type
  end

  test "upload PDF valide ⇒ import créé et job enfilé" do
    sign_in_as

    assert_enqueued_with(job: MenuImportJob) do
      post admin_menu_imports_path, params: { file: pdf_upload }
    end
    import = @restaurant.menu_imports.last
    assert import.pending?
    assert_equal "application/pdf", import.file.blob.content_type
  end

  test "upload sans fichier ⇒ 422" do
    sign_in_as
    assert_no_difference -> { MenuImport.count } do
      post admin_menu_imports_path
    end
    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /Aucun fichier/
  end

  test "type invalide (txt) ⇒ 422 sans créer d'import" do
    sign_in_as
    assert_no_difference -> { MenuImport.count } do
      post admin_menu_imports_path, params: { file: upload(file_fixture("plat.txt"), content_type: "text/plain", filename: "carte.txt") }
    end
    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /Format non pris en charge/
  end

  test "faux JPEG (contenu texte déguisé) ⇒ 422 validation MIME réelle" do
    sign_in_as
    assert_no_difference -> { MenuImport.count } do
      post admin_menu_imports_path,
           params: { file: upload(file_fixture("plat.txt"), content_type: "image/jpeg", filename: "faux.jpg") }
    end
    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /ne correspond pas à son type/
  end

  test "HEIC ⇒ 422 avec message de conversion clair" do
    sign_in_as
    assert_no_difference -> { MenuImport.count } do
      post admin_menu_imports_path,
           params: { file: upload(file_fixture("plat.jpg"), content_type: "image/heic", filename: "carte.heic") }
    end
    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /HEIC.*convert/
  end

  test "fichier trop volumineux (> 10 Mo) ⇒ 422" do
    sign_in_as
    Dir.mktmpdir do |dir|
      path = File.join(dir, "enorme.jpg")
      File.binwrite(path, "\xFF\xD8\xFF".b + ("0" * (10.megabytes + 1)))
      assert_no_difference -> { MenuImport.count } do
        post admin_menu_imports_path, params: { file: upload(path, content_type: "image/jpeg", filename: "enorme.jpg") }
      end
    end
    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /10 Mo/
  end

  test "show pending affiche l'attente, le repli polling ≤ 5 s et le flux Turbo" do
    sign_in_as
    import = draft_import(status: "pending", draft: {})

    get admin_menu_import_path(import)

    assert_response :success
    assert_select "[data-controller='status-poll'][data-status-poll-interval-value='3000']"
    assert_select "turbo-cable-stream-source"
    assert_select "[role=status]", text: /Analyse de votre carte en cours/
  end

  test "show failed affiche l'erreur, conserve le fichier et renvoie vers la saisie manuelle" do
    sign_in_as
    import = draft_import(status: "failed", draft: {})
    import.mark_failed!(MenuImportVision::TimeoutError.new("Délai dépassé"))

    get admin_menu_import_path(import)

    assert_response :success
    assert_select "[role=alert]", text: /momentanément indisponible/
    assert_select "a[href='/admin/menu']", text: /Saisir ma carte manuellement/
    assert import.reload.file.attached?
    assert_select "form[action='#{publish_admin_menu_import_path(import)}']", count: 0
  end

  test "show draft affiche le brouillon éditable avec les prix en euros" do
    sign_in_as
    import = draft_import

    get admin_menu_import_path(import)

    assert_response :success
    assert_select "input[name='menu_import[categories][0][name]'][value='Kebabs']"
    assert_select "input[name='menu_import[categories][0][items][0][name]'][value='Kebab classique']"
    assert_select "input[name='menu_import[categories][0][items][0][price_euros]'][value='8,50']"
    assert_select "form[action='#{publish_admin_menu_import_path(import)}']"
    assert_select "form[action='#{abandon_admin_menu_import_path(import)}']"
    assert_select "#menu_import_state[aria-live]", count: 0
    assert_select "#menu_import_announcement.sr-only[role='status'][aria-live='polite']"
    assert_select "form form", count: 0
  end

  test "PATCH update corrige un prix, supprime une ligne, ajoute un plat et préserve les options" do
    sign_in_as
    import = draft_import

    patch admin_menu_import_path(import), params: { menu_import: { categories: {
      "0" => {
        name: "Kebabs",
        items: {
          "0" => { uid: "u1", name: "Kebab classique", description: "Viande", price_euros: "9,50", station: "cuisine", _destroy: "0" },
          "1" => { name: "Plat supprimé", price_euros: "5,00", station: "cuisine", _destroy: "1" },
          "2" => { name: "Frites", description: "Maison", price_euros: "3,50", station: "cuisine" }
        }
      },
      "1" => { name: "Catégorie supprimée", _destroy: "1", items: {} }
    } } }

    assert_redirected_to admin_menu_import_path(import)
    draft = import.reload.draft
    assert_equal 1, draft["categories"].size
    items = draft["categories"][0]["items"]
    assert_equal [ "Kebab classique", "Frites" ], items.map { |i| i["name"] }
    assert_equal 950, items[0]["price_cents"]
    assert_equal "u1", items[0]["uid"]
    assert_equal 1, items[0]["options"].size, "les options extraites sont conservées à l'édition"
    assert_equal 350, items[1]["price_cents"]
    assert_equal "cuisine", items[1]["station"]
    assert import.reload.draft?
  end

  test "PATCH update avec prix invalide ⇒ 422 sans modifier le brouillon" do
    sign_in_as
    import = draft_import
    avant = import.draft

    patch admin_menu_import_path(import), params: { menu_import: { categories: {
      "0" => { name: "Kebabs", items: {
        "0" => { uid: "u1", name: "Kebab classique", price_euros: "abc", station: "cuisine" }
      } }
    } } }

    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /Prix invalide/
    assert_equal avant, import.reload.draft
  end

  test "PATCH update sans aucun plat ⇒ 422" do
    sign_in_as
    import = draft_import

    patch admin_menu_import_path(import), params: { menu_import: { categories: {
      "0" => { name: "Kebabs", items: {
        "0" => { uid: "u1", name: "", price_euros: "8,50", _destroy: "1" }
      } }
    } } }

    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /au moins un plat/
  end

  test "PATCH update d'un import qui n'est pas en brouillon ⇒ redirection sans modification" do
    sign_in_as
    import = draft_import(status: "failed", draft: {})

    patch admin_menu_import_path(import), params: { menu_import: { categories: {} } }

    assert_redirected_to admin_menu_import_path(import)
    assert_equal({}, import.reload.draft)
  end

  test "POST publish crée les catégories, plats et options du brouillon puis purge le fichier" do
    sign_in_as
    import = draft_import

    assert_difference -> { @restaurant.categories.count } => 1,
                      -> { @restaurant.menu_items.count } => 1,
                      -> { OptionGroup.count } => 1 do
      post publish_admin_menu_import_path(import)
    end

    assert_redirected_to "/admin/menu"
    assert import.reload.published?
    plat = @restaurant.menu_items.find_by!(name: "Kebab classique")
    assert_equal 850, plat.price_cents
    assert_equal "Sauce", plat.option_groups.first.name

    perform_enqueued_jobs only: ActiveStorage::PurgeJob
    assert_not import.reload.file.attached?
  end

  test "POST publish sur un import qui n'est pas un brouillon ne crée rien" do
    sign_in_as
    import = draft_import(status: "failed", draft: default_draft)

    assert_no_difference -> { @restaurant.menu_items.count } do
      post publish_admin_menu_import_path(import)
    end
    assert_redirected_to admin_menu_import_path(import)
    assert import.reload.failed?
  end

  test "POST publish avec brouillon invalide reste en brouillon avec message" do
    sign_in_as
    draft = { "categories" => [ { "name" => "Cat", "items" => [ { "uid" => "u1", "name" => "Plat", "price_cents" => nil, "station" => "cuisine" } ] } ] }
    import = draft_import(draft: draft)

    assert_no_difference -> { @restaurant.menu_items.count } do
      post publish_admin_menu_import_path(import)
    end
    assert_redirected_to admin_menu_import_path(import)
    assert import.reload.draft?
    follow_redirect!
    assert_select "[role=alert]"
  end

  test "POST abandon ne crée rien et marque le brouillon abandonné" do
    sign_in_as
    import = draft_import
    avant_items = @restaurant.menu_items.count

    assert_no_difference -> { Category.count }, -> { MenuItem.count } do
      post abandon_admin_menu_import_path(import)
    end

    assert_redirected_to "/admin/menu"
    import.reload
    assert import.abandoned?
    assert_equal avant_items, @restaurant.menu_items.count
  end

  test "POST abandon sur un import publié ou déjà abandonné : refusé avec message clair" do
    sign_in_as
    publie = draft_import
    publie.publish!

    post abandon_admin_menu_import_path(publie)
    assert_redirected_to admin_menu_import_path(publie)
    assert_match(/ne peut plus être abandonné/, flash[:alert])
    assert publie.reload.published?

    deja_abandonne = draft_import(status: "abandoned", draft: {})
    post abandon_admin_menu_import_path(deja_abandonne)
    assert_redirected_to admin_menu_import_path(deja_abandonne)
    assert deja_abandonne.reload.abandoned?
  end

  test "upload PDF de plus de 5 pages ⇒ 422 avec message clair" do
    sign_in_as
    Dir.mktmpdir do |dir|
      path = File.join(dir, "long.pdf")
      pages = (1..6).map { |i| "%PDF-1.4\n#{i} 0 obj << /Type /Page >> endobj\n" }.join
      File.binwrite(path, "#{pages}%%EOF\n")
      assert_no_difference -> { MenuImport.count } do
        post admin_menu_imports_path, params: { file: upload(path, content_type: "application/pdf", filename: "long.pdf") }
      end
    end
    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /6 pages.*5 maximum/m
  end

  test "échec d'enregistrement de l'import ⇒ 422 sans job enfilé" do
    sign_in_as
    original_save = MenuImport.instance_method(:save)
    MenuImport.define_method(:save) { false }
    begin
      assert_no_difference -> { MenuImport.count } do
        assert_no_enqueued_jobs only: MenuImportJob do
          post admin_menu_imports_path, params: { file: jpeg_upload }
        end
      end
    ensure
      MenuImport.define_method(:save, original_save)
    end

    assert_response :unprocessable_entity
    assert_select "form[action='#{admin_menu_imports_path}']"
  end

  test "PATCH update ignore catégories et plats sans nom et conserve les valides" do
    sign_in_as
    import = draft_import

    patch admin_menu_import_path(import), params: { menu_import: { categories: {
      "0" => { name: "  ", items: { "0" => { name: "Orphelin", price_euros: "5,00", station: "cuisine" } } },
      "1" => { name: "Kebabs", items: {
        "0" => { uid: "u1", name: "Kebab classique", price_euros: "8,50", station: "cuisine" },
        "1" => { name: "  ", price_euros: "5,00", station: "cuisine" }
      } }
    } } }

    assert_redirected_to admin_menu_import_path(import)
    draft = import.reload.draft
    assert_equal [ "Kebabs" ], draft["categories"].map { |c| c["name"] }
    assert_equal [ "Kebab classique" ], draft["categories"][0]["items"].map { |i| i["name"] }
  end

  test "PATCH update sans catégories ni plats fournis ⇒ 422 sans rien modifier" do
    sign_in_as
    import = draft_import
    avant = import.draft

    patch admin_menu_import_path(import), params: { menu_import: { autre: "x" } }
    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /au moins un plat/
    assert_equal avant, import.reload.draft

    patch admin_menu_import_path(import), params: { menu_import: { categories: { "0" => { name: "Kebabs" } } } }
    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /au moins un plat/
    assert_equal avant, import.reload.draft
  end

  test "PATCH update tolère un brouillon existant dont un plat n'a pas d'uid" do
    sign_in_as
    import = draft_import(draft: { "categories" => [ { "name" => "Kebabs", "items" => [
      { "name" => "Ancien plat", "price_cents" => 500, "station" => "cuisine" }
    ] } ] })

    patch admin_menu_import_path(import), params: { menu_import: { categories: {
      "0" => { name: "Kebabs", items: {
        "0" => { uid: "u1", name: "Kebab classique", price_euros: "8,50", station: "cuisine" }
      } }
    } } }

    assert_redirected_to admin_menu_import_path(import)
    assert_equal [ "Kebab classique" ], import.reload.draft["categories"][0]["items"].map { |i| i["name"] }
  end

  test "scoping restaurant : un import d'un autre restaurant est introuvable (404)" do
    sign_in_as
    autre = draft_import(restaurant: @other_restaurant)

    get admin_menu_import_path(autre)
    assert_response :not_found

    patch admin_menu_import_path(autre), params: { menu_import: { categories: {} } }
    assert_response :not_found

    post publish_admin_menu_import_path(autre)
    assert_response :not_found

    post abandon_admin_menu_import_path(autre)
    assert_response :not_found

    assert autre.reload.draft?
    assert_no_difference -> { @restaurant.menu_items.count } do
      post publish_admin_menu_import_path(autre)
    end
  end
end
