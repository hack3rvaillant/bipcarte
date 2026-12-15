require "test_helper"

class PlaceOrderTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "place-order-resto")
    @table = @restaurant.tables.create!(label: "Table 1")
    @other_table = @restaurant.tables.create!(label: "Table 2")
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)

    @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850, station: "cuisine")
    @taille = @kebab.option_groups.create!(name: "Taille", required: true, min_sel: 1, max_sel: 1, position: 0)
    @normal = @taille.options.create!(name: "Normal", price_delta_cents: 0, position: 0)
    @xxl = @taille.options.create!(name: "XXL", price_delta_cents: 250, position: 1)
    @supplements = @kebab.option_groups.create!(name: "Suppléments", required: false, min_sel: 0, max_sel: 2, position: 1)
    @cheddar = @supplements.options.create!(name: "Cheddar", price_delta_cents: 80, position: 0)
    @feta = @supplements.options.create!(name: "Feta", price_delta_cents: 100, position: 1)
    @frites = @supplements.options.create!(name: "Oignons frits", price_delta_cents: 50, position: 2)

    @epuise = @restaurant.menu_items.create!(category: @category, name: "Kebab épuisé", price_cents: 900,
      station: "cuisine", available: false)
    @eau = @restaurant.menu_items.create!(category: @category, name: "Eau minérale", price_cents: 200, station: "bar")
  end

  def place(items: :default, table: @table, key: nil)
    if items == :default
      items = [ { "menu_item_id" => @kebab.id, "qty" => 2, "option_ids" => [ @xxl.id, @cheddar.id ],
                  "note" => "Sans oignons" } ]
    end
    PlaceOrder.new(table: table, items: items, idempotency_key: key).call
  end

  test "crée une commande received complète : ticket #001, round 1, items snapshotés, event initial" do
    result = place

    assert result.success?, result.error
    order = result.order
    assert_equal "received", order.status
    assert_equal 1, order.ticket_number
    assert_equal "#001", order.ticket_label
    assert_equal Date.current, order.ticket_date
    assert_equal @table, order.table
    assert_equal @restaurant, order.restaurant

    assert_equal 1, order.order_rounds.count
    round = order.order_rounds.first
    assert_equal 1, round.round_number

    assert_equal 1, round.order_items.count
    item = round.order_items.first
    assert_equal @kebab, item.menu_item
    assert_equal "Kebab classique", item.name_snapshot
    # (8,50 + 2,50 + 0,80) = 11,80 € unitaire.
    assert_equal 1180, item.unit_price_cents
    assert_equal 2, item.qty
    assert_equal "Sans oignons", item.note
    assert_equal "cuisine", item.station
    assert_equal [
      { "group_name" => "Taille", "name" => "XXL", "price_delta_cents" => 250 },
      { "group_name" => "Suppléments", "name" => "Cheddar", "price_delta_cents" => 80 }
    ], item.options_snapshot

    event = order.order_events.first
    assert_nil event.from_status
    assert_equal "received", event.to_status
    assert_equal "client", event.actor
  end

  test "les prix sont relus en base : un prix client falsifié est ignoré" do
    result = place(items: [ {
      "menu_item_id" => @kebab.id, "qty" => 1, "option_ids" => [ @normal.id ],
      "price_cents" => 1, "unit_price_cents" => 1, "price" => 0, "total_cents" => 0,
      "options" => [ { "option_id" => @normal.id, "price_delta_cents" => 0 } ]
    } ])

    assert result.success?, result.error
    item = result.order.order_rounds.first.order_items.first
    assert_equal 850, item.unit_price_cents
    assert_equal [ { "group_name" => "Taille", "name" => "Normal", "price_delta_cents" => 0 } ], item.options_snapshot
  end

  test "la numérotation journalière est propre à chaque restaurant et redémarre à minuit" do
    jour_j = Time.current.beginning_of_day
    jour_j_plus_1 = jour_j + 1.day

    travel_to jour_j + 9.hours do
      first = place.order
      assert_equal 1, first.ticket_number
      assert_equal jour_j.to_date, first.ticket_date

      autre = Restaurant.create!(name: "Autre", slug: "place-order-autre")
      autre_table = autre.tables.create!(label: "Table 1")
      autre_categorie = autre.categories.create!(name: "Plats")
      autre_plat = autre.menu_items.create!(category: autre_categorie, name: "Sandwich", price_cents: 500)
      result = place(table: autre_table, items: [ { "menu_item_id" => autre_plat.id, "qty" => 1 } ])
      assert_equal 1, result.order.ticket_number
      assert_equal jour_j.to_date, result.order.ticket_date
    end

    travel_to jour_j_plus_1 + 9.hours do
      second = place.order
      assert_equal 1, second.ticket_number
      assert_equal jour_j_plus_1.to_date, second.ticket_date
    end
  end

  test "rejette un plat indisponible sans créer de commande" do
    result = place(items: [ { "menu_item_id" => @epuise.id, "qty" => 1 } ])

    assert_not result.success?
    assert_match(/plus disponible/, result.error)
    assert_equal 0, Order.count
  end

  test "rejette un plat inconnu ou appartenant à un autre restaurant" do
    autre = Restaurant.create!(name: "Autre", slug: "place-order-autre")
    autre_categorie = autre.categories.create!(name: "Plats")
    plat_autre = autre.menu_items.create!(category: autre_categorie, name: "Sandwich", price_cents: 500)

    inconnu = place(items: [ { "menu_item_id" => 999_999, "qty" => 1 } ])
    assert_not inconnu.success?
    assert_match(/introuvable/, inconnu.error)

    etranger = place(items: [ { "menu_item_id" => plat_autre.id, "qty" => 1 } ])
    assert_not etranger.success?
    assert_equal 0, Order.count
  end

  test "rejette une option inconnue ou d'un autre groupe" do
    option_inconnue = place(items: [ { "menu_item_id" => @kebab.id, "qty" => 1,
      "option_ids" => [ @normal.id, 999_999 ] } ])
    assert_not option_inconnue.success?
    assert_match(/inconnue/, option_inconnue.error)

    option_autre_plat = place(items: [ { "menu_item_id" => @eau.id, "qty" => 1,
      "option_ids" => [ @normal.id ] } ])
    assert_not option_autre_plat.success?
    assert_equal 0, Order.count
  end

  test "rejette min/max non respectés" do
    obligatoire_manquant = place(items: [ { "menu_item_id" => @kebab.id, "qty" => 1, "option_ids" => [] } ])
    assert_not obligatoire_manquant.success?
    assert_match(/Taille/, obligatoire_manquant.error)

    trop_de_supplements = place(items: [ { "menu_item_id" => @kebab.id, "qty" => 1,
      "option_ids" => [ @normal.id, @cheddar.id, @feta.id, @frites.id ] } ])
    assert_not trop_de_supplements.success?
    assert_match(/Suppléments/, trop_de_supplements.error)
    assert_equal 0, Order.count
  end

  test "rejette quantité <= 0, note > 140 et panier vide" do
    [ 0, -1, "abc" ].each do |qty|
      result = place(items: [ { "menu_item_id" => @eau.id, "qty" => qty } ])
      assert_not result.success?, "quantité #{qty.inspect} aurait dû être refusée"
    end

    note_longue = place(items: [ { "menu_item_id" => @eau.id, "qty" => 1, "note" => "a" * 141 } ])
    assert_not note_longue.success?
    assert_match(/140/, note_longue.error)

    vide = place(items: [])
    assert_not vide.success?
    assert_match(/vide/, vide.error)

    assert_not place(items: nil).success?
    assert_equal 0, Order.count
  end

  test "rejette une ligne malformée" do
    result = PlaceOrder.new(table: @table, items: [ "pas-un-hash" ]).call

    assert_not result.success?
    assert_equal 0, Order.count
  end

  test "rejette strictement les types du payload sans coercition" do
    cas_invalides = [
      { "menu_item_id" => @eau.id, "qty" => 1, "option_ids" => { "a" => 1 } },
      { "menu_item_id" => @eau.id, "qty" => 2_000_000_000_000 },
      { "menu_item_id" => @eau.id, "qty" => 100 },
      { "menu_item_id" => @eau.id, "qty" => 1.9 },
      { "menu_item_id" => @eau.id, "qty" => "2" },
      { "menu_item_id" => @eau.id },
      { "menu_item_id" => @eau.id, "qty" => 1, "note" => 123 },
      { "menu_item_id" => @eau.id, "qty" => 1, "note" => "a\u0000b" },
      { "menu_item_id" => @kebab.id, "qty" => 1, "option_ids" => [ "#{@normal.id}junk" ] },
      { "menu_item_id" => @kebab.id, "qty" => 1, "option_ids" => [ @normal.id.to_s ] }
    ]

    cas_invalides.each do |ligne|
      result = place(items: [ ligne ])
      assert_not result.success?, "aurait dû être refusé : #{ligne.inspect}"
    end
    assert_equal 0, Order.count
  end

  test "rejette un panier avec une ligne non-objet parmi des lignes valides" do
    result = place(items: [ { "menu_item_id" => @eau.id, "qty" => 1 }, "junk" ])

    assert_not result.success?
    assert_match(/invalide/i, result.error)
    assert_equal 0, Order.count
  end

  test "idempotence : deux envois avec la même clé créent une seule commande" do
    first = place(key: "cle-uuid-1")
    second = place(key: "cle-uuid-1")

    assert first.success?
    assert second.success?
    assert_equal first.order.id, second.order.id
    assert_equal first.order.ticket_label, second.order.ticket_label
    assert second.reused?
    assert_equal 1, Order.count
    assert_equal 1, OrderEvent.count
  end

  test "idempotence : la même clé sur une autre table crée une autre commande" do
    first = place(key: "cle-uuid-2")
    second = place(table: @other_table, items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ], key: "cle-uuid-2")

    assert_equal 2, Order.count
    assert_not_equal first.order.id, second.order.id
  end

  test "idempotence : une clé trop longue est refusée" do
    result = place(key: "k" * 129)

    assert_not result.success?
    assert_equal 0, Order.count
  end

  test "idempotence : l'index unique protège la course sur (table, clé)" do
    order = place(key: "cle-uuid-3").order

    doublon = @table.orders.new(restaurant: @restaurant, ticket_number: 99, ticket_date: Date.current,
      idempotency_key: "cle-uuid-3")
    assert_not doublon.valid?
    assert_raises(ActiveRecord::RecordNotUnique) do
      Order.transaction(requires_new: true) do
        Order.insert_all!([ { restaurant_id: @restaurant.id, table_id: @table.id, ticket_number: 98,
          ticket_date: Date.current, status: "received", idempotency_key: "cle-uuid-3",
          created_at: Time.current, updated_at: Time.current } ])
      end
    end
    assert_equal order.id, @table.orders.find_by(idempotency_key: "cle-uuid-3").id
  end

  test "rate-limit : une seconde commande sur la même table moins de 5 s après est refusée" do
    first = place
    assert first.success?

    second = place(items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ])
    assert_not second.success?
    assert second.rate_limited?
    assert_match(/patienter/, second.error)
    assert_equal 1, Order.count
  end

  test "rate-limit : une autre table ou plus de 5 s après est autorisée" do
    assert place.success?

    autre_table = place(table: @other_table, items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ])
    assert autre_table.success?

    travel 6.seconds do
      apres = place(items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ])
      assert apres.success?, apres.error
    end
  end

  test "le rate-limit ne bloque pas un rejeu idempotent de la même clé" do
    first = place(key: "cle-uuid-4")
    rejeu = place(key: "cle-uuid-4")

    assert first.success?
    assert rejeu.success?
    assert rejeu.reused?
    assert_equal 1, Order.count
  end

  # Backpressure : la course rare sur l'index unique (course d'idempotence ou de
  # numérotation de ticket) est rattrapée sans 500 — retry propre puis succès, ou
  # récupération de la commande existante, ou propagation après 3 tentatives.
  test "collision d'index unique : retry puis succès au second essai" do
    service = PlaceOrder.new(table: @table, items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ],
                             idempotency_key: "cle-collision-retry")
    original = service.method(:persist_order)
    essais = 0
    service.define_singleton_method(:persist_order) do |cart|
      essais += 1
      raise ActiveRecord::RecordNotUnique, "collision simulée" if essais == 1

      original.call(cart)
    end

    result = service.call

    assert result.success?, result.error
    assert_equal 2, essais
    assert_equal 1, Order.count
  end

  test "collision d'index unique : une commande déjà présente sous la clé est récupérée" do
    service = PlaceOrder.new(table: @table, items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ],
                             idempotency_key: "cle-collision-recup")
    existante = nil
    service.define_singleton_method(:persist_order) do |_cart|
      existante = @table.orders.create!(restaurant: @restaurant, status: "received",
                                        idempotency_key: "cle-collision-recup")
      raise ActiveRecord::RecordNotUnique, "collision simulée"
    end

    result = service.call

    assert result.reused?
    assert_equal existante.id, result.order.id
    assert_equal 1, @table.orders.count
  end

  test "collision d'index unique sans clé d'idempotence : retry puis succès au second essai" do
    service = PlaceOrder.new(table: @table, items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ])
    original = service.method(:persist_order)
    essais = 0
    service.define_singleton_method(:persist_order) do |cart|
      essais += 1
      raise ActiveRecord::RecordNotUnique, "collision de ticket simulée" if essais == 1

      original.call(cart)
    end

    result = service.call

    assert result.success?, result.error
    assert_equal 2, essais
    assert_equal 1, Order.count
  end

  test "panier invalide sans erreur de ligne : message générique" do
    service = PlaceOrder.new(table: @table, items: [])
    ligne = CartLine.new(menu_item: @eau, option_ids: [], note: nil, quantity: 1)
    ligne.define_singleton_method(:valid?) { false }

    assert_equal "Panier invalide.", service.send(:cart_error_for, Cart.new([ ligne ]))
  end

  test "collision d'index unique persistante : abandon propre après 3 tentatives (pas de 500 silencieuse)" do
    service = PlaceOrder.new(table: @table, items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ],
                             idempotency_key: "cle-collision-boucle")
    essais = 0
    service.define_singleton_method(:persist_order) do |_cart|
      essais += 1
      raise ActiveRecord::RecordNotUnique, "collision simulée"
    end

    assert_raises(ActiveRecord::RecordNotUnique) { service.call }
    assert_equal 3, essais
    assert_equal 0, Order.count
  end

  # F28 : panier mixte valide + épuisé ⇒ refus transactionnel, aucune ligne créée.
  test "un plat disponible passé épuisé pendant la constitution du panier ⇒ refus, aucun enregistrement" do
    @kebab.update!(available: false)

    avant = [ Order.count, OrderRound.count, OrderItem.count, OrderEvent.count ]
    result = place(items: [
      { "menu_item_id" => @kebab.id, "qty" => 1, "option_ids" => [ @normal.id ] },
      { "menu_item_id" => @eau.id, "qty" => 1 }
    ])
    assert_equal avant, [ Order.count, OrderRound.count, OrderItem.count, OrderEvent.count ]

    assert_not result.success?
    assert_match(/#{Regexp.escape(@kebab.name)}.*plus disponible/, result.error)
  end

  test "accepte à nouveau le plat après remise en vente" do
    @kebab.update!(available: false)
    assert_not place.success?

    @kebab.update!(available: true)
    result = place

    assert result.success?, result.error
    assert_equal 1, result.order.order_rounds.first.order_items.count
  end

  test "passage épuisé après coup : les snapshots de la commande existante restent intacts" do
    order = place.order
    item = order.order_rounds.first.order_items.first
    avant = item.attributes.slice("name_snapshot", "unit_price_cents", "qty", "note", "station", "options_snapshot")

    @kebab.update!(available: false)
    item.reload

    assert_equal avant, item.attributes.slice("name_snapshot", "unit_price_cents", "qty", "note", "station", "options_snapshot")
    assert_equal @kebab.id, item.menu_item_id
    assert_equal "received", order.reload.status
    assert_equal 1, order.order_rounds.count
  end
end
