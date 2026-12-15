require "test_helper"

class Admin::OptionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = restaurants(:bipcarte)
    @category = @restaurant.categories.create!(name: "Burgers")
    @item = @restaurant.menu_items.create!(category: @category, name: "Burger", price_cents: 900)
    @group = @item.option_groups.create!(name: "Sauce", required: true, min_sel: 1, max_sel: 2)
    @options_path = "/admin/menu/menu_items/#{@item.id}/option_groups/#{@group.id}/options"
  end

  test "toutes les actions sont refusées sans session et n'écrivent rien" do
    option = @group.options.create!(name: "Blanche", price_delta_cents: 0)

    assert_no_difference -> { Option.count } do
      post @options_path, params: { option: { name: "Cheddar", price_delta_euros: "0,80" } }
    end
    assert_response :redirect
    assert_redirected_to "/admin/login"

    patch "#{@options_path}/#{option.id}", params: { option: { name: "Piraté" } }
    assert_redirected_to "/admin/login"
    assert_equal "Blanche", option.reload.name

    patch "#{@options_path}/#{option.id}/move_down"
    assert_redirected_to "/admin/login"

    assert_no_difference -> { Option.count } do
      delete "#{@options_path}/#{option.id}"
    end
    assert_redirected_to "/admin/login"
  end

  test "GET new et GET edit affichent les formulaires d'option" do
    sign_in_as
    option = @group.options.create!(name: "Blanche", price_delta_cents: 0)

    get "#{@options_path}/new"
    assert_response :success
    assert_select "form input[name='option[name]']"
    assert_select "h1", text: "Nouvelle option"
    assert_select "h1 + p", text: "Groupe « Sauce » — Burger"
    assert_select "nav[aria-label='Fil d\\'Ariane']"
    assert_select "label[for='option_price_delta_euros']", text: "Supplément (€)"
    assert_select "#option_price_delta_euros-hint", text: /0 ou vide/
    assert_select "a", text: "Annuler"

    get "#{@options_path}/#{option.id}/edit"
    assert_response :success
    assert_select "form input[name='option[name]'][value='Blanche']"
    assert_select "h1", text: "Modifier l'option"
    assert_select "h1 + p", text: /Blanche.*Sauce.*Burger/
    assert_select "nav[aria-label='Fil d\\'Ariane']"
    assert_select "a", text: "Annuler"
  end

  test "POST create convertit les euros en centimes et place l'option en fin de groupe" do
    sign_in_as
    @group.options.create!(name: "Blanche", price_delta_cents: 0, position: 0)

    assert_difference -> { Option.count }, 1 do
      post @options_path, params: { option: { name: "Cheddar", price_delta_euros: "0,80" } }
    end

    assert_redirected_to "/admin/menu/menu_items/#{@item.id}/option_groups"
    option = @group.options.order(:id).last
    assert_equal "Cheddar", option.name
    assert_equal 80, option.price_delta_cents
    assert_equal 1, option.position
  end

  test "POST create invalide (supplément négatif ou vide) répond 422" do
    sign_in_as

    assert_no_difference -> { Option.count } do
      post @options_path, params: { option: { name: "Cheddar", price_delta_euros: "-1,00" } }
    end
    assert_response :unprocessable_entity

    assert_no_difference -> { Option.count } do
      post @options_path, params: { option: { name: "Cheddar", price_delta_euros: "" } }
    end
    assert_response :unprocessable_entity
    assert_select "body", text: /supplément/
    assert_select ".bip-form-errors a[href='#option_price_delta_euros']"
    assert_form_error_anchor_targets_exist
  end

  test "PATCH update modifie nom et supplément, 422 si invalide" do
    sign_in_as
    option = @group.options.create!(name: "Blanche", price_delta_cents: 0)

    patch "#{@options_path}/#{option.id}", params: { option: { name: "Sauce blanche", price_delta_euros: "1,50" } }
    assert_redirected_to "/admin/menu/menu_items/#{@item.id}/option_groups"
    option.reload
    assert_equal "Sauce blanche", option.name
    assert_equal 150, option.price_delta_cents

    patch "#{@options_path}/#{option.id}", params: { option: { name: "", price_delta_euros: "1,50" } }
    assert_response :unprocessable_entity
    assert_select "body", text: /doit être rempli/
  end

  test "DELETE destroy supprime l'option" do
    sign_in_as
    option = @group.options.create!(name: "Blanche", price_delta_cents: 0)

    assert_difference -> { Option.count }, -1 do
      delete "#{@options_path}/#{option.id}"
    end

    assert_redirected_to "/admin/menu/menu_items/#{@item.id}/option_groups"
  end

  test "PATCH move_up et move_down réordonnent les options" do
    sign_in_as
    blanche = @group.options.create!(name: "Blanche", price_delta_cents: 0, position: 0)
    harissa = @group.options.create!(name: "Harissa", price_delta_cents: 0, position: 1)

    patch "#{@options_path}/#{harissa.id}/move_up"
    assert_redirected_to "/admin/menu/menu_items/#{@item.id}/option_groups"
    assert_equal %w[Harissa Blanche], @group.options.reload.ordered.map(&:name)

    patch "#{@options_path}/#{harissa.id}/move_down"
    assert_equal %w[Blanche Harissa], @group.options.reload.ordered.map(&:name)
    assert_not blanche.reload.position.negative?
  end

  test "une option ou un groupe hors du plat parent de l'URL renvoie 404" do
    sign_in_as
    other_item = @restaurant.menu_items.create!(category: @category, name: "Pizza", price_cents: 1000)
    other_group = other_item.option_groups.create!(name: "Taille", min_sel: 0, max_sel: 1)
    option = @group.options.create!(name: "Blanche", price_delta_cents: 0)
    other_option = other_group.options.create!(name: "XL", price_delta_cents: 100)

    # option d'un autre groupe via l'URL du groupe Sauce
    patch "#{@options_path}/#{other_option.id}", params: { option: { name: "Piraté" } }
    assert_response :not_found
    assert_equal "XL", other_option.reload.name

    # groupe d'un autre plat via l'URL du plat Burger
    post "/admin/menu/menu_items/#{@item.id}/option_groups/#{other_group.id}/options",
         params: { option: { name: "Piratée", price_delta_euros: "0,50" } }
    assert_response :not_found

    # plat d'un autre restaurant
    other_restaurant = Restaurant.create!(name: "Autre", slug: "admin-options-other")
    other_category = other_restaurant.categories.create!(name: "Pizzas")
    foreign_item = other_restaurant.menu_items.create!(category: other_category, name: "Pizza", price_cents: 1000)
    foreign_group = foreign_item.option_groups.create!(name: "Taille", min_sel: 0, max_sel: 1)

    post "/admin/menu/menu_items/#{foreign_item.id}/option_groups/#{foreign_group.id}/options",
         params: { option: { name: "Piratée", price_delta_euros: "0,50" } }
    assert_response :not_found

    delete "#{@options_path}/#{option.id}"
    assert_response :redirect
  end
end
