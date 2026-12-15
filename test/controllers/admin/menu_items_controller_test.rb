require "test_helper"

class AdminMenuItemsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = restaurants(:bipcarte)
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @item = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850, position: 0)
  end

  test "toutes les actions exigent une session et n'écrivent rien sans session" do
    autre = @restaurant.menu_items.create!(category: @category, name: "Frites", price_cents: 350, position: 1)

    assert_no_difference -> { MenuItem.count } do
      post "/admin/menu_items", params: { menu_item: { category_id: @category.id, name: "Pirate", price_euros: "1,00" } }
    end
    assert_redirected_to "/admin/login"

    patch "/admin/menu_items/#{@item.id}", params: { menu_item: { name: "Piraté", price_euros: "1,00" } }
    assert_redirected_to "/admin/login"
    assert_equal "Kebab classique", @item.reload.name

    assert_no_difference -> { MenuItem.count } do
      delete "/admin/menu_items/#{@item.id}"
    end
    assert_redirected_to "/admin/login"

    patch "/admin/menu_items/#{@item.id}/toggle_available"
    assert_redirected_to "/admin/login"
    assert @item.reload.available

    patch "/admin/menu_items/#{autre.id}/move_up"
    assert_redirected_to "/admin/login"
    assert_equal [ 0, 1 ], [ @item.reload.position, autre.reload.position ]

    get "/admin/menu_items/new"
    assert_redirected_to "/admin/login"

    get "/admin/menu_items/#{@item.id}/edit"
    assert_redirected_to "/admin/login"

    @item.photo.attach(io: File.open(file_fixture("plat.png")), filename: "plat.png", content_type: "image/png")
    delete "/admin/menu_items/#{@item.id}/photo"
    assert_redirected_to "/admin/login"
    assert @item.reload.photo.attached?
  end

  test "créer un plat avec category_id absent renvoie 422 et le message Catégorie obligatoire" do
    sign_in_as

    assert_no_difference -> { MenuItem.count } do
      post "/admin/menu_items", params: { menu_item: { name: "Sans catégorie", price_euros: "5,00" } }
    end

    assert_response :unprocessable_entity
    assert_select ".bip-form-errors", text: /Catégorie obligatoire/
    assert_select ".bip-form-errors a[href='#menu_item_category_id']"
    assert_form_error_anchor_targets_exist
  end

  test "créer un plat avec category_id vide renvoie 422 et le message Catégorie obligatoire" do
    sign_in_as

    assert_no_difference -> { MenuItem.count } do
      post "/admin/menu_items", params: {
        menu_item: { category_id: "", name: "Sans catégorie", price_euros: "5,00" }
      }
    end

    assert_response :unprocessable_entity
    assert_select ".bip-form-errors", text: /Catégorie obligatoire/
  end

  test "affiche le formulaire de nouveau plat pour une catégorie du restaurant" do
    sign_in_as

    get "/admin/menu_items/new", params: { category_id: @category.id }

    assert_response :success
    assert_select "h1", "Nouveau plat"
    assert_select "form input[name='menu_item[category_id]'][value='#{@category.id}']", count: 1
    assert_select "nav[aria-label=\"Fil d'Ariane\"] a[href='/admin/menu']", text: "Carte"
    assert_select "a[href='/admin/menu']", text: "Annuler"
  end

  test "affiche le formulaire de nouveau plat sans catégorie présélectionnée" do
    sign_in_as

    get "/admin/menu_items/new"

    assert_response :success
    assert_select "h1", "Nouveau plat"
  end

  test "supprimer la photo d'un plat qui n'en a pas reste sans effet" do
    sign_in_as

    assert_no_difference -> { ActiveStorage::Blob.count } do
      delete "/admin/menu_items/#{@item.id}/photo"
    end

    assert_redirected_to "/admin/menu"
    assert_equal "Photo supprimée.", flash[:notice]
  end

  test "affiche le formulaire de modification d'un plat" do
    sign_in_as

    get "/admin/menu_items/#{@item.id}/edit"

    assert_response :success
    assert_select "h1", /Kebab classique/
    assert_select "nav[aria-label=\"Fil d'Ariane\"] a[href='/admin/menu']", text: "Carte"
    assert_select "a[href='#{admin_menu_item_option_groups_path(@item)}']", text: "Groupes d'options et options"
  end

  test "le formulaire de nouveau plat refuse une catégorie d'un autre restaurant" do
    autre_resto = Restaurant.create!(name: "Autre", slug: "autre-resto-new")
    cat_autre = autre_resto.categories.create!(name: "Chez lui")
    sign_in_as

    get "/admin/menu_items/new", params: { category_id: cat_autre.id }

    assert_response :not_found
  end

  test "crée un plat complet : photo, prix, allergènes, labels, kcal, poste et disponibilité" do
    sign_in_as

    assert_difference -> { @restaurant.menu_items.count }, 1 do
      post "/admin/menu_items", params: {
        menu_item: {
          category_id: @category.id, name: "Burger maison", description: "Bœuf, cheddar",
          price_euros: "9,90", kcal: "650", labels: [ "vegan", "" ], allergens: [ "gluten", "lait", "" ],
          station: "bar", available: "0", photo: fixture_file_upload("plat.jpg", "image/jpeg")
        }
      }
    end

    assert_redirected_to "/admin/menu"
    assert_equal "Plat « Burger maison » créé.", flash[:notice]

    cree = @restaurant.menu_items.find_by!(name: "Burger maison")
    assert_equal 990, cree.price_cents
    assert_equal "Bœuf, cheddar", cree.description
    assert_equal %w[vegan], cree.labels
    assert_equal %w[gluten lait], cree.allergens
    assert_equal 650, cree.kcal
    assert_equal "bar", cree.station
    assert_not cree.available
    assert cree.photo.attached?
    assert_equal 1, cree.position, "placé en fin de catégorie"
  end

  test "crée un plat avec un prix en point et un poste par défaut cuisine" do
    sign_in_as

    post "/admin/menu_items", params: {
      menu_item: { category_id: @category.id, name: "Frites", price_euros: "3.5" }
    }

    assert_redirected_to "/admin/menu"
    frites = @restaurant.menu_items.find_by!(name: "Frites")
    assert_equal 350, frites.price_cents
    assert_equal "cuisine", frites.station
    assert frites.available
  end

  test "un plat avec un prix vide, non numérique ou négatif est refusé en 422 avec un message clair" do
    sign_in_as

    { "" => /obligatoire/i, "abc" => /valide/i, "-5" => /négatif/i }.each do |saisie, motif|
      assert_no_difference -> { MenuItem.count } do
        post "/admin/menu_items", params: {
          menu_item: { category_id: @category.id, name: "Plat invalide", price_euros: saisie }
        }
      end

      assert_response :unprocessable_entity
      assert_select ".bip-form-errors li", motif
      assert_select ".bip-form-errors a[href='#menu_item_price_euros']"
      assert_form_error_anchor_targets_exist
    end
  end

  test "un poste forgé hors liste est refusé et n'écrit rien" do
    sign_in_as

    assert_no_difference -> { MenuItem.count } do
      post "/admin/menu_items", params: {
        menu_item: { category_id: @category.id, name: "Plat", price_euros: "5,00", station: "plonge" }
      }
    end

    assert_response :unprocessable_entity
    assert_select ".bip-form-errors li", /poste/i
    assert_form_error_anchor_targets_exist
  end

  test "un paramètre non autorisé est ignoré par les strong params" do
    sign_in_as

    post "/admin/menu_items", params: {
      menu_item: { category_id: @category.id, name: "Plat", price_euros: "5,00", restaurant_id: 999_999, position: 42 }
    }

    assert_redirected_to "/admin/menu"
    cree = @restaurant.menu_items.find_by!(name: "Plat")
    assert_equal @restaurant.id, cree.restaurant_id
    assert_equal 1, cree.position
  end

  test "une catégorie d'un autre restaurant est refusée en 404 à la création" do
    autre_resto = Restaurant.create!(name: "Autre", slug: "autre-resto-item")
    cat_autre = autre_resto.categories.create!(name: "Chez lui")
    sign_in_as

    assert_no_difference -> { MenuItem.count } do
      post "/admin/menu_items", params: {
        menu_item: { category_id: cat_autre.id, name: "Plat", price_euros: "5,00" }
      }
    end

    assert_response :not_found
  end

  test "modifier un plat : prix, champs et photo" do
    sign_in_as

    patch "/admin/menu_items/#{@item.id}", params: {
      menu_item: {
        name: "Kebab XXL", price_euros: "10,5", kcal: "700", station: "cuisine",
        labels: [ "halal" ], allergens: [ "gluten", "sesame" ], available: "1",
        photo: fixture_file_upload("plat.png", "image/png")
      }
    }

    assert_redirected_to "/admin/menu"
    @item.reload
    assert_equal "Kebab XXL", @item.name
    assert_equal 1050, @item.price_cents
    assert_equal 700, @item.kcal
    assert_equal %w[halal], @item.labels
    assert_equal %w[gluten sesame], @item.allergens
    assert @item.available
    assert @item.photo.attached?
    assert_equal "image/png", @item.photo.content_type
  end

  test "modifier un plat avec un prix invalide répond 422 sans rien changer" do
    sign_in_as

    patch "/admin/menu_items/#{@item.id}", params: { menu_item: { price_euros: "abc" } }

    assert_response :unprocessable_entity
    assert_select ".bip-form-errors li", /valide/i
    assert_equal 850, @item.reload.price_cents
  end

  test "une photo trop lourde ou d'un format non accepté est refusée en 422" do
    sign_in_as

    assert_no_difference -> { ActiveStorage::Blob.count } do
      post "/admin/menu_items", params: {
        menu_item: { category_id: @category.id, name: "Plat txt", price_euros: "5,00",
                     photo: fixture_file_upload("plat.txt", "text/plain") }
      }
    end
    assert_response :unprocessable_entity
    assert_select ".bip-form-errors li", /format/i

    lourde = Rails.root.join("tmp", "photo_trop_lourde_#{SecureRandom.hex(4)}.jpg")
    File.binwrite(lourde, File.binread(file_fixture("plat.jpg").to_s) + ("0" * (6 * 1024 * 1024)))
    begin
      assert_no_difference -> { ActiveStorage::Blob.count } do
        post "/admin/menu_items", params: {
          menu_item: { category_id: @category.id, name: "Plat lourd", price_euros: "5,00",
                       photo: Rack::Test::UploadedFile.new(lourde, "image/jpeg") }
        }
      end
      assert_response :unprocessable_entity
      assert_select ".bip-form-errors li", /5 Mo/
    ensure
      FileUtils.rm_f(lourde)
    end
  end

  test "supprimer la photo d'un plat la purge" do
    sign_in_as
    @item.photo.attach(fixture_file_upload("plat.jpg", "image/jpeg"))
    assert @item.photo.attached?

    assert_difference -> { ActiveStorage::Blob.count }, -1 do
      delete "/admin/menu_items/#{@item.id}/photo"
    end

    assert_redirected_to "/admin/menu"
    assert_equal "Photo supprimée.", flash[:notice]
    assert_not @item.reload.photo.attached?
  end

  test "basculer la disponibilité : épuisé puis remis en vente" do
    sign_in_as

    patch "/admin/menu_items/#{@item.id}/toggle_available"
    assert_redirected_to "/admin/menu"
    assert_not @item.reload.available

    patch "/admin/menu_items/#{@item.id}/toggle_available"
    assert_redirected_to "/admin/menu"
    assert @item.reload.available
  end

  # F28 : la bascule explicite (`available=false` / `available=true`) est idempotente :
  # un double clic sur « Marquer épuisé » laisse le plat épuisé (pas de re-bascule).
  test "bascule explicite idempotente : double clic sur épuisé laisse le plat épuisé" do
    sign_in_as

    patch "/admin/menu_items/#{@item.id}/toggle_available", params: { available: "false" }
    assert_redirected_to "/admin/menu"
    assert_not @item.reload.available
    assert_equal "Plat marqué épuisé.", flash[:notice]

    patch "/admin/menu_items/#{@item.id}/toggle_available", params: { available: "false" }
    assert_redirected_to "/admin/menu"
    assert_not @item.reload.available
    assert_equal "Plat marqué épuisé.", flash[:notice]

    patch "/admin/menu_items/#{@item.id}/toggle_available", params: { available: "true" }
    assert_redirected_to "/admin/menu"
    assert @item.reload.available
    assert_equal "Plat remis en vente.", flash[:notice]

    patch "/admin/menu_items/#{@item.id}/toggle_available", params: { available: "true" }
    assert_redirected_to "/admin/menu"
    assert @item.reload.available
    assert_equal "Plat remis en vente.", flash[:notice]
  end

  test "bascule sans paramètre disponible conserve le comportement toggle" do
    sign_in_as

    patch "/admin/menu_items/#{@item.id}/toggle_available"
    assert_not @item.reload.available

    patch "/admin/menu_items/#{@item.id}/toggle_available"
    assert @item.reload.available
  end

  test "bascule explicite : 0 et 1 acceptés comme false et true" do
    sign_in_as

    patch "/admin/menu_items/#{@item.id}/toggle_available", params: { available: "0" }
    assert_redirected_to "/admin/menu"
    assert_not @item.reload.available

    patch "/admin/menu_items/#{@item.id}/toggle_available", params: { available: "1" }
    assert_redirected_to "/admin/menu"
    assert @item.reload.available
  end

  test "bascule explicite : valeur invalide ne modifie pas l'état et alerte" do
    sign_in_as

    patch "/admin/menu_items/#{@item.id}/toggle_available", params: { available: "valeur-invalide" }
    assert_redirected_to "/admin/menu"
    assert_equal "Valeur de disponibilité invalide.", flash[:alert]
    assert @item.reload.available

    @item.update!(available: false)

    patch "/admin/menu_items/#{@item.id}/toggle_available", params: { available: "" }
    assert_redirected_to "/admin/menu"
    assert_equal "Valeur de disponibilité invalide.", flash[:alert]
    assert_not @item.reload.available
  end

  test "monter et descendre un plat échangent sa position dans la catégorie" do
    sign_in_as
    frites = @restaurant.menu_items.create!(category: @category, name: "Frites", price_cents: 350, position: 1)

    patch "/admin/menu_items/#{frites.id}/move_up"
    assert_redirected_to "/admin/menu"
    assert_equal [ frites.id, @item.id ], @category.menu_items.order(:position, :id).pluck(:id)

    patch "/admin/menu_items/#{frites.id}/move_down"
    assert_redirected_to "/admin/menu"
    assert_equal [ @item.id, frites.id ], @category.menu_items.order(:position, :id).pluck(:id)
  end

  test "supprimer un plat jamais commandé le retire avec ses groupes d'options" do
    sign_in_as
    @item.option_groups.create!(name: "Sauce")

    assert_difference -> { MenuItem.count }, -1 do
      delete "/admin/menu_items/#{@item.id}"
    end

    assert_redirected_to "/admin/menu"
    assert_equal "Plat supprimé.", flash[:notice]
    assert_equal 0, OptionGroup.where(menu_item_id: @item.id).count
  end

  test "supprimer un plat déjà commandé est refusé proprement avec un message" do
    sign_in_as
    commande = @restaurant.orders.create!(table: @restaurant.tables.create!(label: "Table 1"))
    round = commande.order_rounds.create!
    round.order_items.create!(menu_item: @item, name_snapshot: @item.name, unit_price_cents: @item.price_cents, qty: 1)

    assert_no_difference -> { MenuItem.count } do
      delete "/admin/menu_items/#{@item.id}"
    end

    assert_redirected_to "/admin/menu"
    assert_match(/déjà été commandé/, flash[:alert])
    assert MenuItem.exists?(@item.id)
  end

  test "un plat d'un autre restaurant répond 404" do
    autre_resto = Restaurant.create!(name: "Autre", slug: "autre-resto-item2")
    cat_autre = autre_resto.categories.create!(name: "Chez lui")
    item_autre = autre_resto.menu_items.create!(category: cat_autre, name: "Kebab adverse", price_cents: 800)
    sign_in_as

    get "/admin/menu_items/#{item_autre.id}/edit"
    assert_response :not_found

    patch "/admin/menu_items/#{item_autre.id}", params: { menu_item: { name: "Piraté" } }
    assert_response :not_found
    assert_equal "Kebab adverse", item_autre.reload.name

    patch "/admin/menu_items/#{item_autre.id}/toggle_available"
    assert_response :not_found
    assert item_autre.reload.available

    patch "/admin/menu_items/#{item_autre.id}/move_up"
    assert_response :not_found

    delete "/admin/menu_items/#{item_autre.id}"
    assert_response :not_found
    assert MenuItem.exists?(item_autre.id)
  end
end
