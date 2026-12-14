require "application_system_test_case"

class AdminOptionGroupsTest < ApplicationSystemTestCase
  setup do
    @restaurant = restaurants(:bipcarte)
    @category = @restaurant.categories.create!(name: "Burgers")
    @item = @restaurant.menu_items.create!(category: @category, name: "Burger", price_cents: 900)
    @groups_path = "/admin/menu/menu_items/#{@item.id}/option_groups"
  end

  test "le gérant crée un groupe obligatoire, ajoute des options, réordonne et supprime" do
    ui_sign_in_as_admin
    visit @groups_path

    click_link "Nouveau groupe d'options"
    fill_in "Nom", with: "Sauce"
    check "Obligatoire"
    fill_in "Minimum", with: "1"
    fill_in "Maximum", with: "2"
    click_button "Créer le groupe d'options"

    assert_current_path @groups_path
    assert_text "Sauce"
    assert_text "Obligatoire"
    assert_text "1 à 2 choix"

    click_link "Ajouter une option"
    fill_in "Nom", with: "Blanche"
    fill_in "Supplément (€)", with: "0,00"
    click_button "Ajouter l'option"
    assert_current_path @groups_path
    assert_text "Blanche"

    click_link "Ajouter une option"
    fill_in "Nom", with: "Cheddar"
    fill_in "Supplément (€)", with: "0,80"
    click_button "Ajouter l'option"
    assert_text "Cheddar"
    assert_text "0,80 €"

    # Réordonnancement par bouton ↑ sans JavaScript : Cheddar remonte avant Blanche
    within all(".option").last do
      click_button "↑"
    end
    assert_current_path @groups_path
    assert_equal %w[Cheddar Blanche], all(".option-name").map { |node| node.text.strip }

    # Suppression du groupe (et de ses options)
    within first(".option-group > .option-group__actions") do
      click_button "Supprimer"
    end
    assert_current_path @groups_path
    assert_no_css ".option-group"
    assert_no_text "Cheddar"
    assert_no_text "Blanche"
  end

  test "groupe obligatoire avec minimum 0 est refusé avec un message français" do
    ui_sign_in_as_admin
    visit @groups_path

    click_link "Nouveau groupe d'options"
    fill_in "Nom", with: "Sauce"
    check "Obligatoire"
    fill_in "Minimum", with: "0"
    fill_in "Maximum", with: "2"
    click_button "Créer le groupe d'options"

    assert_equal 422, page.status_code
    assert_text "doit être supérieur ou égal à 1 quand le groupe est obligatoire"
  end

  test "depuis /admin/menu, le lien d'aperçu et les liens vers les options d'un plat sont présents" do
    ui_sign_in_as_admin
    table = @restaurant.tables.create!(label: "5", active: true)

    visit "/admin/menu"
    assert_link "Voir la carte client", href: "/r/kebab-admin/t/#{table.token}"

    within("#menu_item_#{@item.id}") { click_link "Options" }
    assert_current_path @groups_path

    visit "/admin/menu_items/#{@item.id}/edit"
    assert_link "Groupes d'options et options", href: @groups_path
  end

  test "le lien d'aperçu client dépend de la présence d'une table active" do
    ui_sign_in_as_admin
    visit @groups_path

    assert_text "Créez d'abord une table"
    assert_link "Gérer les tables", href: "/admin/tables"

    table = @restaurant.tables.create!(label: "7", active: true)
    visit @groups_path

    assert_no_text "Créez d'abord une table"
    assert_link "Voir la carte client", href: "/r/kebab-admin/t/#{table.token}"
  end
end
