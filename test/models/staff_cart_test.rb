require "test_helper"

class StaffCartTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "staff-cart-resto")
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)

    @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850, station: "cuisine")
    @taille = @kebab.option_groups.create!(name: "Taille", required: true, min_sel: 1, max_sel: 1, position: 0)
    @normal = @taille.options.create!(name: "Normal", price_delta_cents: 0, position: 0)
    @xxl = @taille.options.create!(name: "XXL", price_delta_cents: 250, position: 1)
    @supplements = @kebab.option_groups.create!(name: "Suppléments", required: false, min_sel: 0, max_sel: 2, position: 1)
    @cheddar = @supplements.options.create!(name: "Cheddar", price_delta_cents: 80, position: 0)
    @eau = @restaurant.menu_items.create!(category: @category, name: "Eau minérale", price_cents: 200, station: "bar")
    @epuise = @restaurant.menu_items.create!(category: @category, name: "Kebab épuisé", price_cents: 900, available: false)

    @autre = Restaurant.create!(name: "Autre", slug: "staff-cart-autre")
    @autre_categorie = @autre.categories.create!(name: "Plats")
    @plat_autre = @autre.menu_items.create!(category: @autre_categorie, name: "Sandwich", price_cents: 500)
  end

  def cart(session = {})
    StaffCart.new(@restaurant, session)
  end

  test "ajoute une ligne valide, calcule le total via Cart/CartLine et expose un payload typé" do
    c = cart
    assert c.empty?
    assert c.add(menu_item_id: @kebab.id, qty: 2, option_ids: [ @xxl.id, @cheddar.id ], note: "Sans oignons")

    assert_not c.empty?
    assert_equal 1, c.lines.size
    line = c.lines.first
    assert_equal @kebab, line.cart_line.menu_item
    assert_equal 1180, line.cart_line.unit_price_cents
    assert_equal 2, line.cart_line.quantity
    assert_equal 2_360, c.total_cents
    assert_equal "23,60 €", c.total_label

    assert_equal [ {
      "menu_item_id" => @kebab.id,
      "qty" => 2,
      "option_ids" => [ @xxl.id, @cheddar.id ],
      "note" => "Sans oignons"
    } ], c.items_payload
  end

  test "le panier persiste dans la session passée" do
    session = {}
    assert cart(session).add(menu_item_id: @eau.id, qty: 1)

    reloaded = cart(session)
    assert_equal 1, reloaded.lines.size
    assert_equal @eau, reloaded.lines.first.cart_line.menu_item
  end

  test "refuse un plat indisponible ou d'un autre restaurant" do
    c = cart

    assert_not c.add(menu_item_id: @epuise.id, qty: 1)
    assert_match(/disponible/, c.error)

    assert_not c.add(menu_item_id: @plat_autre.id, qty: 1)
    assert_match(/introuvable/, c.error)

    assert_not c.add(menu_item_id: 999_999, qty: 1)
    assert c.empty?
  end

  test "refuse option inconnue, groupe obligatoire non satisfait, note > 140 et quantité invalide" do
    c = cart

    assert_not c.add(menu_item_id: @kebab.id, qty: 1, option_ids: [ 999_999 ])
    assert_match(/option inconnue/i, c.error)

    assert_not c.add(menu_item_id: @kebab.id, qty: 1)
    assert_match(/Taille.*1 choix minimum/, c.error)

    assert_not c.add(menu_item_id: @kebab.id, qty: 1, option_ids: [ @normal.id ], note: "a" * 141)
    assert_match(/140/, c.error)

    assert_not c.add(menu_item_id: @kebab.id, qty: 0, option_ids: [ @normal.id ])
    assert_not c.add(menu_item_id: @kebab.id, qty: 100, option_ids: [ @normal.id ])
    assert_match(/Quantité invalide/, c.error)

    assert c.empty?
  end

  test "incrémente, décrémente (retire à 1) et retire une ligne" do
    c = cart
    assert c.add(menu_item_id: @kebab.id, qty: 2, option_ids: [ @normal.id ])

    assert c.increment(0)
    assert_equal 3, c.lines.first.cart_line.quantity

    assert c.decrement(0)
    assert_equal 2, c.lines.first.cart_line.quantity

    assert c.decrement(0)
    assert_equal 1, c.lines.first.cart_line.quantity

    assert c.decrement(0)
    assert c.empty?

    assert c.add(menu_item_id: @eau.id, qty: 1)
    assert c.remove(0)
    assert c.empty?

    assert_not c.remove(0)
    assert_not c.increment(42)
    assert_not c.decrement(42)
  end

  test "l'incrément est plafonné à 99 et clear! vide le panier" do
    c = cart
    assert c.add(menu_item_id: @eau.id, qty: 99)
    assert_not c.increment(0)
    assert_equal 99, c.lines.first.cart_line.quantity

    c.clear!
    assert c.empty?
  end

  test "une ligne dont le plat a été supprimé depuis l'ajout est ignorée à l'affichage" do
    c = cart
    assert c.add(menu_item_id: @eau.id, qty: 1)

    @eau.destroy!

    assert_empty c.lines
    assert c.empty?
    assert_equal 0, c.total_cents
    assert_equal [], c.items_payload
  end

  test "plafonne le panier à MAX_LINES lignes : refus propre, aucune écriture" do
    session = {}
    c = cart(session)
    StaffCart::MAX_LINES.times do
      assert c.add(menu_item_id: @eau.id, qty: 1)
    end
    assert_equal StaffCart::MAX_LINES, c.lines.size

    snapshot = session[StaffCart::SESSION_KEY].deep_dup
    assert_not c.add(menu_item_id: @eau.id, qty: 1)
    assert_match(/Panier plein/i, c.error)
    assert_match(/10/, c.error)
    assert_equal StaffCart::MAX_LINES, c.lines.size
    assert_equal snapshot, session[StaffCart::SESSION_KEY]
  end

  test "plafonne la taille sérialisée du panier (note de 140 caractères à échapper) avant MAX_LINES" do
    session = {}
    c = cart(session)
    added = 0
    50.times do
      break unless c.add(menu_item_id: @eau.id, qty: 1, note: "\"" * 140)

      added += 1
    end

    assert_operator added, :>=, 1
    assert_operator added, :<, StaffCart::MAX_LINES
    assert_match(/Panier plein.*taille/i, c.error)
    assert_operator c.items_payload.sum { |item| item.to_json.bytesize }, :<=, StaffCart::MAX_SESSION_BYTES
  end

  test "une entrée orpheline (plat supprimé) libère sa place dans le plafond" do
    session = {}
    c = cart(session)
    StaffCart::MAX_LINES.times { assert c.add(menu_item_id: @eau.id, qty: 1) }

    @eau.destroy!
    assert c.add(menu_item_id: @kebab.id, qty: 1, option_ids: [ @normal.id ])
    assert_equal 1, c.lines.size
    assert_equal [ @kebab.id ], session[StaffCart::SESSION_KEY].map { |entry| entry["menu_item_id"] }
  end

  test "refuse une note contenant un octet NUL dès l'ajout" do
    c = cart

    assert_not c.add(menu_item_id: @eau.id, qty: 1, note: "sans\u0000oignons")
    assert_match(/Note invalide/, c.error)
    assert c.empty?
  end
end
