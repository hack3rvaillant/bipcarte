require "application_system_test_case"

class AdminDemoDataFlowTest < ApplicationSystemTestCase
  setup do
    @restaurant = restaurants(:bipcarte)
  end

  test "le gérant injecte le jeu de démo depuis l'onboarding, puis voit qu'il est déjà présent" do
    ui_sign_in_as_admin
    visit "/admin/onboarding"

    click_button "Injecter un jeu de données de démo"

    assert_current_path "/admin/onboarding"
    assert_text "Jeu de données de démo injecté"
    assert_text "Ajouté : 4 catégories, 10 plats et 4 tables."
    assert_text "Total pour votre restaurant : 4 catégories, 10 plats, 4 tables."
    assert_equal 4, @restaurant.categories.count
    assert_equal 10, @restaurant.menu_items.count
    assert_equal 4, @restaurant.tables.count

    click_button "Injecter un jeu de données de démo"

    assert_current_path "/admin/onboarding"
    assert_text "Jeu de données de démo déjà présent"
    assert_text "Aucune donnée n'a été ajoutée"
    assert_equal 4, @restaurant.categories.count
    assert_equal 10, @restaurant.menu_items.count
    assert_equal 4, @restaurant.tables.count
  end

  test "le bouton de démo est accessible depuis le tableau de bord" do
    ui_sign_in_as_admin
    visit "/admin"

    assert_selector "form[action='/admin/demo_data']"
    click_button "Injecter un jeu de données de démo"

    assert_current_path "/admin/onboarding"
    assert_text "Jeu de données de démo injecté"
    assert_equal 4, @restaurant.tables.count
  end
end
