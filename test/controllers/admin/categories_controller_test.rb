require "test_helper"

class AdminCategoriesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = restaurants(:bipcarte)
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
  end

  test "toutes les actions exigent une session et n'écrivent rien sans session" do
    autre = @restaurant.categories.create!(name: "Boissons", position: 1)

    assert_no_difference -> { Category.count } do
      post "/admin/categories", params: { category: { name: "Frites" } }
    end
    assert_redirected_to "/admin/login"

    patch "/admin/categories/#{@category.id}", params: { category: { name: "Pirate" } }
    assert_redirected_to "/admin/login"
    assert_equal "Kebabs", @category.reload.name

    assert_no_difference -> { Category.count } do
      delete "/admin/categories/#{@category.id}"
    end
    assert_redirected_to "/admin/login"

    patch "/admin/categories/#{autre.id}/move_up"
    assert_redirected_to "/admin/login"
    assert_equal [ 0, 1 ], [ @category.reload.position, autre.reload.position ]

    get "/admin/categories/new"
    assert_redirected_to "/admin/login"

    get "/admin/categories/#{@category.id}/edit"
    assert_redirected_to "/admin/login"
  end

  test "affiche le formulaire de nouvelle catégorie" do
    sign_in_as

    get "/admin/categories/new"

    assert_response :success
    assert_select "h1", "Nouvelle catégorie"
    assert_select "form[action='/admin/categories'] input[name='category[name]']"
  end

  test "affiche le formulaire de modification d'une catégorie" do
    sign_in_as

    get "/admin/categories/#{@category.id}/edit"

    assert_response :success
    assert_select "h1", /Kebabs/
    assert_select "form[action='/admin/categories/#{@category.id}']"
  end

  test "créer une catégorie la place en fin de liste et revient sur la carte" do
    sign_in_as

    assert_difference -> { @restaurant.categories.count }, 1 do
      post "/admin/categories", params: { category: { name: "Desserts" } }
    end

    assert_redirected_to "/admin/menu"
    assert_equal "Catégorie « Desserts » créée.", flash[:notice]
    nouvelle = @restaurant.categories.find_by!(name: "Desserts")
    assert_equal 1, nouvelle.position
  end

  test "créer une catégorie invalide réaffiche le formulaire en 422 avec l'erreur" do
    sign_in_as

    assert_no_difference -> { Category.count } do
      post "/admin/categories", params: { category: { name: "" } }
    end

    assert_response :unprocessable_entity
    assert_select "form[action='/admin/categories']"
    assert_select ".bip-form-errors li", /nom/i
  end

  test "créer une catégorie au nom déjà pris est refusé en 422" do
    sign_in_as

    assert_no_difference -> { Category.count } do
      post "/admin/categories", params: { category: { name: "Kebabs" } }
    end

    assert_response :unprocessable_entity
    assert_select ".bip-form-errors li", /déjà utilisé/i
  end

  test "modifier une catégorie la met à jour et revient sur la carte" do
    sign_in_as

    patch "/admin/categories/#{@category.id}", params: { category: { name: "Kebabs & Assiettes" } }

    assert_redirected_to "/admin/menu"
    assert_equal "Kebabs & Assiettes", @category.reload.name
  end

  test "modifier une catégorie avec un nom vide répond 422" do
    sign_in_as

    patch "/admin/categories/#{@category.id}", params: { category: { name: "" } }

    assert_response :unprocessable_entity
    assert_select ".bip-form-errors li", /nom/i
    assert_equal "Kebabs", @category.reload.name
  end

  test "monter et descendre une catégorie échangent sa position" do
    sign_in_as
    boissons = @restaurant.categories.create!(name: "Boissons", position: 1)

    patch "/admin/categories/#{boissons.id}/move_up"

    assert_redirected_to "/admin/menu"
    assert_equal [ boissons.id, @category.id ], @restaurant.categories.ordered.pluck(:id)

    patch "/admin/categories/#{boissons.id}/move_down"

    assert_redirected_to "/admin/menu"
    assert_equal [ @category.id, boissons.id ], @restaurant.categories.ordered.pluck(:id)
  end

  test "supprimer une catégorie vide la retire" do
    sign_in_as

    assert_difference -> { Category.count }, -1 do
      delete "/admin/categories/#{@category.id}"
    end

    assert_redirected_to "/admin/menu"
    assert_equal "Catégorie supprimée.", flash[:notice]
  end

  test "supprimer une catégorie qui contient des plats est refusé avec un message" do
    sign_in_as
    @restaurant.menu_items.create!(category: @category, name: "Kebab", price_cents: 850)

    assert_no_difference -> { Category.count } do
      delete "/admin/categories/#{@category.id}"
    end

    assert_redirected_to "/admin/menu"
    assert_match(/contient des plats/, flash[:alert])
    assert Category.exists?(@category.id)
  end

  test "une catégorie d'un autre restaurant répond 404" do
    autre_resto = Restaurant.create!(name: "Autre", slug: "autre-resto-cat")
    cat_autre = autre_resto.categories.create!(name: "Chez lui", position: 0)
    sign_in_as

    get "/admin/categories/#{cat_autre.id}/edit"
    assert_response :not_found

    patch "/admin/categories/#{cat_autre.id}", params: { category: { name: "Piraté" } }
    assert_response :not_found
    assert_equal "Chez lui", cat_autre.reload.name

    delete "/admin/categories/#{cat_autre.id}"
    assert_response :not_found
    assert Category.exists?(cat_autre.id)

    patch "/admin/categories/#{cat_autre.id}/move_up"
    assert_response :not_found
  end
end
