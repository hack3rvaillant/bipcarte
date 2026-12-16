require "test_helper"

# COM-95 — les messages renvoyés au client par PlaceOrder et PlaceOrder::Payload
# proviennent des clés i18n fr-FR (config/locales/fr-FR.yml), à texte constant.
class PlaceOrderI18nTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "place-order-i18n-resto")
    @table = @restaurant.tables.create!(label: "Table 1")
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)

    @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850, station: "cuisine")
    @epuise = @restaurant.menu_items.create!(category: @category, name: "Kebab épuisé", price_cents: 900,
      station: "cuisine", available: false)
    @eau = @restaurant.menu_items.create!(category: @category, name: "Eau minérale", price_cents: 200, station: "bar")
  end

  def place(items: :default, table: @table, key: nil, actor: "client")
    if items == :default
      items = [ { "menu_item_id" => @kebab.id, "qty" => 1, "option_ids" => [] } ]
    end
    PlaceOrder.new(table: table, items: items, idempotency_key: key, actor: actor).call
  end

  test "rate-limit client : message issu de la clé fr-FR" do
    assert place.success?

    result = place(items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ])

    assert result.rate_limited?
    assert_equal I18n.t("bipcarte.place_order.errors.rate_limited"), result.error
    assert_equal "Veuillez patienter quelques secondes avant de passer une nouvelle commande.", result.error
  end

  test "rate-limit staff : message issu de la clé fr-FR" do
    PlaceOrder::STAFF_RATE_LIMIT_MAX.times do
      order = @restaurant.orders.create!(table: @table, status: "received")
      order.order_events.create!(from_status: nil, to_status: "received", actor: "staff")
    end

    result = place(actor: "staff", key: "rafale-i18n")

    assert result.rate_limited?
    assert_equal I18n.t("bipcarte.place_order.errors.staff_rate_limited"), result.error
    assert_equal "Trop de commandes en peu de temps. Veuillez patienter un instant avant de réessayer.",
      result.error
  end

  test "erreurs de commande : messages issus des clés fr-FR" do
    cle_invalide = place(key: "k" * 129)
    assert_equal I18n.t("bipcarte.place_order.errors.idempotency_key_invalid"), cle_invalide.error
    assert_equal "Clé d'idempotence invalide.", cle_invalide.error

    @table.update!(active: false)
    table_inactive = place
    assert_equal I18n.t("bipcarte.place_order.errors.table_inactive"), table_inactive.error
    assert_equal "Cette table n'est pas active.", table_inactive.error
    @table.update!(active: true)

    introuvable = place(items: [ { "menu_item_id" => 999_999, "qty" => 1 } ])
    assert_equal I18n.t("bipcarte.place_order.errors.menu_item_not_found"), introuvable.error
    assert_equal "Plat introuvable.", introuvable.error

    epuise = place(items: [ { "menu_item_id" => @epuise.id, "qty" => 1 } ])
    assert_equal I18n.t("bipcarte.place_order.errors.menu_item_unavailable", name: @epuise.name), epuise.error
    assert_equal "« Kebab épuisé » n'est plus disponible.", epuise.error
  end

  test "erreurs de commande existante : messages issus des clés fr-FR" do
    autre_table = @restaurant.tables.create!(label: "Table 2")
    commande_autre_table = @restaurant.orders.create!(table: autre_table, status: "received")
    introuvable = PlaceOrder.new(table: @table, items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ],
      order: commande_autre_table).call
    assert_equal I18n.t("bipcarte.place_order.errors.order_not_found"), introuvable.error
    assert_equal "Commande introuvable.", introuvable.error

    commande_terminee = @restaurant.orders.create!(table: @table, status: "served")
    terminee = PlaceOrder.new(table: @table, items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ],
      order: commande_terminee).call
    assert_equal I18n.t("bipcarte.place_order.errors.order_closed"), terminee.error
    assert_equal "Cette commande est terminée.", terminee.error
  end

  test "panier invalide sans détail : message issu de la clé fr-FR" do
    service = PlaceOrder.new(table: @table, items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ])

    assert_equal I18n.t("bipcarte.place_order.errors.cart_invalid"), service.send(:cart_error_for, Cart.new([]))
    assert_equal "Panier invalide.", service.send(:cart_error_for, Cart.new([]))
  end

  test "tour ajouté par le staff au-delà du quota : message client historique (iso-comportement)" do
    PlaceOrder::STAFF_RATE_LIMIT_MAX.times do
      commande = @restaurant.orders.create!(table: @table, status: "received")
      commande.order_events.create!(from_status: nil, to_status: "received", actor: "staff")
    end
    commande = @restaurant.orders.create!(table: @table, status: "received")
    commande.order_events.create!(from_status: nil, to_status: "received", actor: "staff")

    result = PlaceOrder.new(table: @table, order: commande, actor: "staff",
      items: [ { "menu_item_id" => @eau.id, "qty" => 1 } ]).call

    assert result.rate_limited?
    # Avant COM-95, persist_round renvoyait RATE_LIMIT_MESSAGE pour tous les acteurs :
    # le texte affiché reste identique, seule la clé i18n a changé.
    assert_equal I18n.t("bipcarte.place_order.errors.rate_limited"), result.error
    assert_equal "Veuillez patienter quelques secondes avant de passer une nouvelle commande.", result.error
    assert_equal 0, commande.order_rounds.count
  end

  test "toutes les clés i18n attendues de PlaceOrder existent dans fr-FR" do
    cles = {
      "bipcarte.place_order.errors.rate_limited" => {},
      "bipcarte.place_order.errors.staff_rate_limited" => {},
      "bipcarte.place_order.errors.idempotency_key_invalid" => {},
      "bipcarte.place_order.errors.table_inactive" => {},
      "bipcarte.place_order.errors.menu_item_not_found" => {},
      "bipcarte.place_order.errors.menu_item_unavailable" => { name: "Kebab" },
      "bipcarte.place_order.errors.order_not_found" => {},
      "bipcarte.place_order.errors.order_closed" => {},
      "bipcarte.place_order.errors.cart_invalid" => {},
      "bipcarte.place_order.errors.payload.cart_empty" => {},
      "bipcarte.place_order.errors.payload.line_invalid" => {},
      "bipcarte.place_order.errors.payload.quantity_invalid" => { max: PlaceOrder::Payload::MAX_QUANTITY },
      "bipcarte.place_order.errors.payload.options_invalid" => {},
      "bipcarte.place_order.errors.payload.note_invalid" => {},
      "bipcarte.place_order.errors.payload.note_too_long" => { max: CartLine::MAX_NOTE_LENGTH }
    }

    cles.each do |cle, options|
      valeur = I18n.t(cle, **options)
      assert_kind_of String, valeur, "clé i18n manquante : #{cle}"
      assert valeur.present?, "clé i18n vide : #{cle}"
    end
  end

  test "payload : messages issus des clés fr-FR" do
    vide = place(items: [])
    assert_equal I18n.t("bipcarte.place_order.errors.payload.cart_empty"), vide.error
    assert_equal "Le panier est vide.", vide.error

    ligne_invalide = place(items: [ "pas-un-hash" ])
    assert_equal I18n.t("bipcarte.place_order.errors.payload.line_invalid"), ligne_invalide.error
    assert_equal "Ligne de panier invalide.", ligne_invalide.error

    plat_introuvable = place(items: [ { "menu_item_id" => "1", "qty" => 1 } ])
    assert_equal I18n.t("bipcarte.place_order.errors.menu_item_not_found"), plat_introuvable.error

    quantite = place(items: [ { "menu_item_id" => @eau.id, "qty" => 0 } ])
    assert_equal I18n.t("bipcarte.place_order.errors.payload.quantity_invalid", max: PlaceOrder::Payload::MAX_QUANTITY),
      quantite.error
    assert_equal "Quantité invalide (entier entre 1 et 99 attendu).", quantite.error

    options = place(items: [ { "menu_item_id" => @eau.id, "qty" => 1, "option_ids" => [ "abc" ] } ])
    assert_equal I18n.t("bipcarte.place_order.errors.payload.options_invalid"), options.error
    assert_equal "Options invalides.", options.error

    note_invalide = place(items: [ { "menu_item_id" => @eau.id, "qty" => 1, "note" => "a\u0000b" } ])
    assert_equal I18n.t("bipcarte.place_order.errors.payload.note_invalid"), note_invalide.error
    assert_equal "Note invalide.", note_invalide.error

    note_longue = place(items: [ { "menu_item_id" => @eau.id, "qty" => 1, "note" => "a" * 141 } ])
    assert_equal I18n.t("bipcarte.place_order.errors.payload.note_too_long", max: CartLine::MAX_NOTE_LENGTH),
      note_longue.error
    assert_equal "La note est trop longue (140 caractères maximum).", note_longue.error
  end
end
