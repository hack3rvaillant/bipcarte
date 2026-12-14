require "application_system_test_case"

class CustomerMenuTest < ApplicationSystemTestCase
  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    @table = @restaurant.tables.create!(label: "Table 7", token: "table-12-abc123", active: true)
    @kebabs = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @boissons = @restaurant.categories.create!(name: "Boissons", position: 1)
    @kebab = @restaurant.menu_items.create!(category: @kebabs, name: "Kebab classique", price_cents: 850,
      description: "Galette, dinde, crudités, sauce blanche.", kcal: 620, labels: %w[halal],
      allergens: %w[gluten lait moutarde], station: "cuisine", position: 0, available: true)
    @epuise = @restaurant.menu_items.create!(category: @kebabs, name: "Kebab épuisé", price_cents: 900,
      station: "cuisine", position: 1, available: false)
    @eau = @restaurant.menu_items.create!(category: @boissons, name: "Eau minérale", price_cents: 200,
      station: "bar", position: 0, available: true)
  end

  test "le client scanne le QR de sa table et arrive sur la carte" do
    visit "/r/bipcarte/t/table-12-abc123"

    assert_selector "h1", text: "Carte"
    assert_selector "main[data-slug='bipcarte'][data-token='table-12-abc123']"
    assert_title "Carte — Bipcarte"
    assert_text "Kebab du Coin"
    assert_text "Table 7"
    assert_text "Kebabs"
    assert_text "Boissons"
    assert_no_text "Kebab épuisé"
  end

  test "le client ouvre la fiche d'un plat et voit description, kcal, labels et allergènes" do
    visit "/r/bipcarte/t/table-12-abc123"

    within "#item-#{@kebab.id}" do
      assert_text "Kebab classique"
      assert_text "8,50 €"
      find("summary").click
      assert_text "Galette, dinde, crudités, sauce blanche."
      assert_text "620 kcal"
      assert_text "Halal"
      assert_text "Gluten, Lait, Moutarde"
    end
  end

  test "la page carte est mobile-first avec le viewport configuré" do
    visit "/r/bipcarte/t/table-12-abc123"

    assert_selector "meta[name='viewport'][content='width=device-width,initial-scale=1']", visible: :all
  end
end
