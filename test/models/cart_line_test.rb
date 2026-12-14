require "test_helper"

class CartLineTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Test Resto", slug: "test-panier")
    @category = @restaurant.categories.create!(name: "Kebabs")
    @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850)

    @taille = @kebab.option_groups.create!(name: "Taille", required: true, min_sel: 1, max_sel: 1, position: 0)
    @normal = @taille.options.create!(name: "Normal", price_delta_cents: 0, position: 0)
    @xxl = @taille.options.create!(name: "XXL", price_delta_cents: 250, position: 1)

    @supplements = @kebab.option_groups.create!(name: "Suppléments", required: false, min_sel: 0, max_sel: 2, position: 1)
    @cheddar = @supplements.options.create!(name: "Cheddar", price_delta_cents: 80, position: 0)
    @feta = @supplements.options.create!(name: "Feta", price_delta_cents: 100, position: 1)
    @frites = @supplements.options.create!(name: "Oignons frits", price_delta_cents: 50, position: 2)

    @autre_plat = @restaurant.menu_items.create!(category: @category, name: "Frites", price_cents: 350)
    @autre_groupe = @autre_plat.option_groups.create!(name: "Sauce", required: false, min_sel: 0, max_sel: 1)
    @autre_option = @autre_groupe.options.create!(name: "Mayo", price_delta_cents: 0)
  end

  test "prix de ligne : (prix plat + suppléments) × quantité" do
    ligne = CartLine.new(menu_item: @kebab, option_ids: [ @xxl.id, @cheddar.id ], quantity: 2)

    assert ligne.valid?, ligne.errors.full_messages.to_sentence
    assert_equal 1180, ligne.unit_price_cents
    assert_equal 2360, ligne.total_cents
    assert_equal "23,60 €", ligne.total_label
  end

  test "prix de ligne sans options ni supplément : prix du plat × quantité" do
    ligne = CartLine.new(menu_item: @autre_plat, quantity: 3)

    assert ligne.valid?
    assert_equal 1050, ligne.total_cents
  end

  test "groupe obligatoire non satisfait ⇒ ligne invalide" do
    ligne = CartLine.new(menu_item: @kebab, option_ids: [], quantity: 1)

    assert_not ligne.valid?
    assert_includes ligne.errors.full_messages.join(" "), "Taille"
  end

  test "groupe obligatoire satisfait au minimum ⇒ ligne valide" do
    ligne = CartLine.new(menu_item: @kebab, option_ids: [ @normal.id ], quantity: 1)

    assert ligne.valid?, ligne.errors.full_messages.to_sentence
  end

  test "dépassement de max_sel ⇒ ligne invalide" do
    ligne = CartLine.new(menu_item: @kebab, option_ids: [ @normal.id, @cheddar.id, @feta.id, @frites.id ], quantity: 1)

    assert_not ligne.valid?
    assert_includes ligne.errors.full_messages.join(" "), "Suppléments"
  end

  test "groupe facultatif vide ⇒ ligne valide" do
    ligne = CartLine.new(menu_item: @kebab, option_ids: [ @normal.id ], quantity: 1)
    assert ligne.valid?

    sans_supplement = CartLine.new(menu_item: @autre_plat, option_ids: [], quantity: 1)
    assert sans_supplement.valid?
  end

  test "groupe facultatif partiellement rempli sous min_sel ⇒ ligne invalide" do
    groupe = @kebab.option_groups.create!(name: "Sauces", required: false, min_sel: 2, max_sel: 3)
    sauce1 = groupe.options.create!(name: "Blanche", price_delta_cents: 0)
    sauce2 = groupe.options.create!(name: "Harissa", price_delta_cents: 0)

    incomplete = CartLine.new(menu_item: @kebab, option_ids: [ @normal.id, sauce1.id ], quantity: 1)
    assert_not incomplete.valid?
    assert_includes incomplete.errors.full_messages.join(" "), "Sauces"

    complete = CartLine.new(menu_item: @kebab, option_ids: [ @normal.id, sauce1.id, sauce2.id ], quantity: 1)
    assert complete.valid?, complete.errors.full_messages.to_sentence
  end

  test "option d'un autre plat ⇒ ligne invalide" do
    ligne = CartLine.new(menu_item: @kebab, option_ids: [ @normal.id, @autre_option.id ], quantity: 1)

    assert_not ligne.valid?
    assert_includes ligne.errors.full_messages.join(" "), "inconnue"
  end

  test "note de 140 caractères acceptée, 141 refusée, note vide acceptée" do
    assert CartLine.new(menu_item: @autre_plat, note: "a" * 140).valid?
    assert CartLine.new(menu_item: @autre_plat, note: nil).valid?
    assert CartLine.new(menu_item: @autre_plat, note: "").valid?

    trop_longue = CartLine.new(menu_item: @autre_plat, note: "a" * 141)
    assert_not trop_longue.valid?
    assert_includes trop_longue.errors.full_messages.join(" "), "140"
  end

  test "quantité nulle, négative ou non entière ⇒ ligne invalide" do
    assert_not CartLine.new(menu_item: @autre_plat, quantity: 0).valid?
    assert_not CartLine.new(menu_item: @autre_plat, quantity: -1).valid?
    assert_not CartLine.new(menu_item: @autre_plat, quantity: "abc").valid?
  end

  test "accepte les identifiants d'options en chaîne et les déduplique" do
    ligne = CartLine.new(menu_item: @kebab, option_ids: [ @normal.id.to_s, @normal.id.to_s ], quantity: 1)

    assert ligne.valid?
    assert_equal [ @normal ], ligne.selected_options
  end
end
