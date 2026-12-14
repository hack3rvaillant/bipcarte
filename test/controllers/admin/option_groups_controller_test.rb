require "test_helper"

class Admin::OptionGroupsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = restaurants(:bipcarte)
    @category = @restaurant.categories.create!(name: "Burgers")
    @item = @restaurant.menu_items.create!(category: @category, name: "Burger", price_cents: 900)
    @groups_path = "/admin/menu/menu_items/#{@item.id}/option_groups"
  end

  test "toutes les actions sont refusées sans session et n'écrivent rien" do
    group = @item.option_groups.create!(name: "Sauce", min_sel: 1, max_sel: 2)
    option = group.options.create!(name: "Blanche", price_delta_cents: 0)

    get @groups_path
    assert_response :redirect
    assert_redirected_to "/admin/login"

    assert_no_difference -> { OptionGroup.count } do
      post @groups_path, params: { option_group: { name: "Sauce", required: true, min_sel: 1, max_sel: 2 } }
    end
    assert_response :redirect
    assert_redirected_to "/admin/login"

    patch "#{@groups_path}/#{group.id}", params: { option_group: { name: "Piraté" } }
    assert_redirected_to "/admin/login"
    assert_equal "Sauce", group.reload.name

    patch "#{@groups_path}/#{group.id}/move_up"
    assert_redirected_to "/admin/login"

    assert_no_difference -> { OptionGroup.count } do
      delete "#{@groups_path}/#{group.id}"
    end
    assert_redirected_to "/admin/login"

    assert_no_difference -> { Option.count } do
      delete "#{@groups_path}/#{group.id}/options/#{option.id}"
    end
    assert_redirected_to "/admin/login"
  end

  test "GET index liste les groupes ordonnés et leurs options" do
    sign_in_as
    sauce = @item.option_groups.create!(name: "Sauce", required: true, min_sel: 1, max_sel: 2, position: 1)
    sauce.options.create!(name: "Cheddar", price_delta_cents: 80, position: 0)
    cuisson = @item.option_groups.create!(name: "Cuisson", min_sel: 0, max_sel: 1, position: 0)

    get @groups_path

    assert_response :success
    assert_select "h1", /Burger/
    names = css_select(".option-group h2, .option-group h3").map { |n| n.text.strip }
    assert_equal [ "Cuisson", "Sauce" ], names
    assert_select ".option-group", text: /Cheddar/
    assert_select ".option-group", text: /0,80/
    assert_includes response.body, cuisson.name
  end

  test "GET index garde un nombre de requêtes borné quel que soit le nombre d'options" do
    sign_in_as
    groupe = @item.option_groups.create!(name: "Sauce", min_sel: 0, max_sel: 3)
    groupe.options.create!(name: "Blanche", price_delta_cents: 0)
    petites = count_queries { get @groups_path }
    assert_response :success

    4.times { |i| groupe.options.create!(name: "Option #{i}", price_delta_cents: 0) }
    grandes = count_queries { get @groups_path }
    assert_response :success

    assert_equal petites, grandes, "les options sont préchargées (pas de N+1)"
  end

  test "GET new et GET edit affichent les formulaires de groupe" do
    sign_in_as
    group = @item.option_groups.create!(name: "Sauce", min_sel: 0, max_sel: 1)

    get "#{@groups_path}/new"
    assert_response :success
    assert_select "form input[name='option_group[name]']"

    get "#{@groups_path}/#{group.id}/edit"
    assert_response :success
    assert_select "form input[name='option_group[name]'][value='Sauce']"
  end

  test "POST create crée un groupe d'options en fin de liste" do
    sign_in_as
    @item.option_groups.create!(name: "Existante", position: 0)

    assert_difference -> { OptionGroup.count }, 1 do
      post @groups_path, params: {
        option_group: { name: "Sauce", required: "1", min_sel: "1", max_sel: "2" }
      }
    end

    assert_redirected_to @groups_path
    group = @item.option_groups.order(:id).last
    assert_equal "Sauce", group.name
    assert group.required?
    assert_equal 1, group.min_sel
    assert_equal 2, group.max_sel
    assert_equal 1, group.position
  end

  test "POST create invalide répond 422 avec les erreurs françaises" do
    sign_in_as

    assert_no_difference -> { OptionGroup.count } do
      post @groups_path, params: {
        option_group: { name: "Sauce", required: "1", min_sel: "0", max_sel: "2" }
      }
    end

    assert_response :unprocessable_entity
    assert_select "body", text: /doit être supérieur ou égal à 1 quand le groupe est obligatoire/
  end

  test "PATCH update modifie le groupe et répond 422 si invalide" do
    sign_in_as
    group = @item.option_groups.create!(name: "Sauce", min_sel: 0, max_sel: 1)

    patch "#{@groups_path}/#{group.id}", params: {
      option_group: { name: "Sauces au choix", required: "1", min_sel: "1", max_sel: "3" }
    }
    assert_redirected_to @groups_path
    group.reload
    assert_equal "Sauces au choix", group.name
    assert group.required?
    assert_equal 3, group.max_sel

    patch "#{@groups_path}/#{group.id}", params: { option_group: { min_sel: "4", max_sel: "2" } }
    assert_response :unprocessable_entity
    assert_select "body", text: /doit être supérieur ou égal à min_sel/
  end

  test "DELETE destroy supprime le groupe et ses options en cascade" do
    sign_in_as
    group = @item.option_groups.create!(name: "Sauce", min_sel: 0, max_sel: 2)
    2.times { |i| group.options.create!(name: "Option #{i}", price_delta_cents: 0) }

    assert_difference -> { OptionGroup.count } => -1, -> { Option.count } => -2 do
      delete "#{@groups_path}/#{group.id}"
    end

    assert_redirected_to @groups_path
  end

  test "PATCH move_up et move_down réordonnent les groupes" do
    sign_in_as
    sauce = @item.option_groups.create!(name: "Sauce", min_sel: 0, max_sel: 1, position: 0)
    boisson = @item.option_groups.create!(name: "Boisson", min_sel: 0, max_sel: 1, position: 1)

    patch "#{@groups_path}/#{boisson.id}/move_up"
    assert_redirected_to @groups_path
    assert_equal %w[Boisson Sauce], @item.option_groups.reload.ordered.map(&:name)

    patch "#{@groups_path}/#{boisson.id}/move_down"
    assert_redirected_to @groups_path
    assert_equal %w[Sauce Boisson], @item.option_groups.reload.ordered.map(&:name)
    assert_equal [ 0, 1 ], [ sauce.reload.position, boisson.reload.position ]
  end

  test "un groupe n'est accessible que via son plat parent" do
    sign_in_as
    other_item = @restaurant.menu_items.create!(category: @category, name: "Pizza", price_cents: 1000)
    group = @item.option_groups.create!(name: "Sauce", min_sel: 0, max_sel: 1)

    patch "/admin/menu/menu_items/#{other_item.id}/option_groups/#{group.id}", params: { option_group: { name: "Hack" } }
    assert_response :not_found

    delete "/admin/menu/menu_items/#{other_item.id}/option_groups/#{group.id}"
    assert_response :not_found
    assert OptionGroup.exists?(group.id)
  end

  test "un plat ou groupe d'un autre restaurant renvoie 404" do
    sign_in_as
    other_restaurant = Restaurant.create!(name: "Autre", slug: "admin-other-resto")
    other_category = other_restaurant.categories.create!(name: "Pizzas")
    other_item = other_restaurant.menu_items.create!(category: other_category, name: "Pizza", price_cents: 1000)
    other_group = other_item.option_groups.create!(name: "Taille", min_sel: 0, max_sel: 1)

    get "/admin/menu/menu_items/#{other_item.id}/option_groups"
    assert_response :not_found

    assert_no_difference -> { OptionGroup.count } do
      post "/admin/menu/menu_items/#{other_item.id}/option_groups",
           params: { option_group: { name: "Piraté", min_sel: 0, max_sel: 1 } }
    end
    assert_response :not_found

    patch "#{@groups_path}/#{other_group.id}", params: { option_group: { name: "Piraté" } }
    assert_response :not_found
    assert_equal "Taille", other_group.reload.name

    delete "#{@groups_path}/#{other_group.id}"
    assert_response :not_found
    assert OptionGroup.exists?(other_group.id)
  end
end
