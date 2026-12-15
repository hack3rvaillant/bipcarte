require "application_system_test_case"

# Parcours JS de l'éditeur de carte : état vide → CTA, et suppressions
# confirmées par Turbo (`data-turbo-confirm`) — refus puis acceptation.
class AdminMenuConfirmationsTest < ApplicationSystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 360, 800 ]

  setup do
    @restaurant = users(:admin).restaurant
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @item = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850, position: 0)
  end

  test "la carte vide propose le CTA de création de première catégorie" do
    @restaurant.menu_items.destroy_all
    @restaurant.categories.destroy_all
    ui_sign_in_as_admin
    visit "/admin/menu"

    assert_selector "h1", text: "Carte"
    assert_text "Votre carte est vide"
    click_link "Créer ma première catégorie"

    assert_current_path "/admin/categories/new"
  end

  test "supprimer un plat demande confirmation : refuser conserve, accepter supprime" do
    ui_sign_in_as_admin
    visit "/admin/menu"

    within("#menu_item_#{@item.id}") do
      dismiss_confirm { click_button "Supprimer" }
    end
    assert MenuItem.exists?(@item.id), "refuser la confirmation ne doit pas supprimer le plat"

    within("#menu_item_#{@item.id}") do
      accept_confirm("Supprimer « Kebab classique » ? Cette action est définitive.") do
        click_button "Supprimer"
      end
    end

    assert_text "Plat supprimé."
    assert_not MenuItem.exists?(@item.id)
  end

  test "supprimer une catégorie demande confirmation avec son nom : refuser conserve, accepter supprime" do
    vide = @restaurant.categories.create!(name: "Desserts", position: 1)
    ui_sign_in_as_admin
    visit "/admin/menu"

    within("#category_#{vide.id}") do
      dismiss_confirm { click_button "Supprimer la catégorie" }
    end
    assert Category.exists?(vide.id), "refuser la confirmation ne doit pas supprimer la catégorie"

    within("#category_#{vide.id}") do
      accept_confirm("Supprimer la catégorie « Desserts » et tous ses plats ? Cette action est définitive.") do
        click_button "Supprimer la catégorie"
      end
    end

    assert_text "Catégorie supprimée."
    assert_not Category.exists?(vide.id)
  end
end
