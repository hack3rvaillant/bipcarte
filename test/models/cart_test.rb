require "test_helper"

class CartTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Test Resto", slug: "test-cart")
    @category = @restaurant.categories.create!(name: "Kebabs")
    @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850)
    @groupe = @kebab.option_groups.create!(name: "Taille", required: true, min_sel: 1, max_sel: 1)
    @normal = @groupe.options.create!(name: "Normal", price_delta_cents: 0)
    @xxl = @groupe.options.create!(name: "XXL", price_delta_cents: 250)

    @boisson = @restaurant.menu_items.create!(category: @category, name: "Eau", price_cents: 200)
  end

  test "panier vide : total nul" do
    panier = Cart.new

    assert panier.valid?
    assert_equal 0, panier.total_cents
    assert_equal "0,00 €", panier.total_label
  end

  test "total du panier multi-lignes et quantités" do
    lignes = [
      CartLine.new(menu_item: @kebab, option_ids: [ @xxl.id ], quantity: 2), # (850 + 250) × 2 = 2200
      CartLine.new(menu_item: @boisson, quantity: 3)                          # 200 × 3 = 600
    ]
    panier = Cart.new(lignes)

    assert panier.valid?
    assert_equal 2800, panier.total_cents
    assert_equal "28,00 €", panier.total_label
  end

  test "panier invalide dès qu'une ligne est invalide" do
    panier = Cart.new([
      CartLine.new(menu_item: @kebab, option_ids: [ @normal.id ], quantity: 1),
      CartLine.new(menu_item: @kebab, option_ids: [], quantity: 1)
    ])

    assert_not panier.valid?
  end
end
