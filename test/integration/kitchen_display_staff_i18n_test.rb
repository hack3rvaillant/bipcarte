require "test_helper"

# COM-99 : les écrans cuisine, affichage et staff lisent leurs textes dans
# config/locales/fr-FR.yml (clés bipcarte.*). Les tests remplacent temporairement
# chaque clé extraite par un marqueur pour prouver que les vues et composants
# passent bien par i18n, puis vérifient que les libellés par défaut sont inchangés.
class KitchenDisplayStaffI18nTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = restaurants(:bipcarte)
    @table = @restaurant.tables.create!(label: "Table 7", token: "i18n-token-7")
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850,
      station: "cuisine", allergens: %w[gluten])
  end

  def create_order(note: "Sans oignons", created_at: Time.current)
    order = @restaurant.orders.create!(table: @table, created_at: created_at)
    round = order.order_rounds.create!
    round.order_items.create!(menu_item: @kebab, name_snapshot: "Kebab classique", unit_price_cents: 850, qty: 2,
      station: "cuisine", note: note,
      options_snapshot: [ { "group_name" => "Taille", "name" => "XXL", "price_delta_cents" => 250 } ])
    [ order, round ]
  end

  test "les libellés par défaut des écrans cuisine, affichage et staff sont inchangés" do
    assert_equal "Cuisine — Bipcarte", I18n.t("bipcarte.kitchen.index.title")
    assert_equal "Cuisine", I18n.t("bipcarte.kitchen.index.heading")
    assert_equal "Bipcarte", I18n.t("bipcarte.kitchen.index.brand")
    assert_equal "Aucune nouvelle commande — la prochaine apparaîtra ici.",
      I18n.t("bipcarte.kitchen.board.empty.received")
    assert_equal "Rien en préparation pour l'instant.", I18n.t("bipcarte.kitchen.board.empty.preparing")
    assert_equal "Aucune commande prête à appeler.", I18n.t("bipcarte.kitchen.board.empty.ready")
    assert_equal "En préparation", I18n.t("bipcarte.kitchen.order_card.transition.preparing")
    assert_equal "Prête", I18n.t("bipcarte.kitchen.order_card.transition.ready")
    assert_equal "Servie / retirée", I18n.t("bipcarte.kitchen.order_card.transition.served")
    assert_equal "à l'instant", I18n.t("bipcarte.kitchen.order_card.elapsed.just_now")
    assert_equal "il y a 7 min", I18n.t("bipcarte.kitchen.order_card.elapsed.minutes", minutes: 7)
    assert_equal "il y a 2 h", I18n.t("bipcarte.kitchen.order_card.elapsed.hours", hours: 2)
    assert_equal "Tour 1", I18n.t("bipcarte.kitchen.order_round.round_title", number: 1)
    assert_equal "Taille : XXL", I18n.t("bipcarte.kitchen.order_round.option_with_group",
      group: "Taille", name: "XXL")
    assert_equal "Note : Sans oignons", I18n.t("bipcarte.kitchen.order_round.note", note: "Sans oignons")
    assert_equal "Allergènes :", I18n.t("bipcarte.kitchen.order_round.allergens")
    assert_equal "Ticket Cuisine", I18n.t("bipcarte.kitchen.order_round.ticket_link", station: "Cuisine")
    assert_equal "Ticket #001 — Cuisine — Bipcarte", I18n.t("bipcarte.kitchen.ticket.title",
      ticket: "#001", station: "Cuisine", restaurant: "Bipcarte")
    assert_equal "← Retour cuisine", I18n.t("bipcarte.kitchen.ticket.back")
    assert_equal "Imprimer", I18n.t("bipcarte.kitchen.ticket.print")
    assert_equal "Poste : Cuisine", I18n.t("bipcarte.kitchen.ticket.station", station: "Cuisine")
    assert_equal "Aucune ligne pour ce poste.", I18n.t("bipcarte.kitchen.ticket.empty")
    assert_equal "À régler au comptoir", I18n.t("bipcarte.kitchen.ticket.payment")
    assert_equal "Commandes prêtes — Bipcarte", I18n.t("bipcarte.display.index.title")
    assert_equal "Commandes prêtes", I18n.t("bipcarte.display.index.heading")
    assert_equal "Bipcarte", I18n.t("bipcarte.display.index.brand")
    assert_equal "Venez au comptoir avec votre numéro", I18n.t("bipcarte.display.index.subtitle")
    assert_equal "Commandez à table · Scannez le QR", I18n.t("bipcarte.display.index.tagline")
    assert_equal "Aucune commande prête", I18n.t("bipcarte.display.ready_orders.empty")
    assert_equal "Prise de commande — Bipcarte", I18n.t("bipcarte.staff.orders.new.title")
    assert_equal "Prise de commande", I18n.t("bipcarte.staff.orders.new.heading")
    assert_equal "Panier vide.", I18n.t("bipcarte.staff.orders.new.cart_empty")
    assert_equal "Ajouter au panier", I18n.t("bipcarte.staff.orders.new.add_to_cart")
    assert_equal " (obligatoire)", I18n.t("bipcarte.staff.orders.new.required_suffix")
    assert_equal "Commande envoyée en cuisine", I18n.t("bipcarte.staff.orders.confirmation.sent")
    assert_equal "Paiement : à régler au comptoir", I18n.t("bipcarte.staff.orders.confirmation.payment")
    assert_equal "Annoncez le numéro au client.", I18n.t("bipcarte.staff.orders.confirmation.announce")
    assert_equal "Écran cuisine", I18n.t("bipcarte.staff.orders.confirmation.kitchen_link")
  end

  test "le board cuisine lit titres, messages de colonne vide et compteurs dans i18n" do
    sign_in_as
    with_translations(
      "bipcarte.kitchen.index.title" => "KDS-TITLE-MARK",
      "bipcarte.kitchen.index.heading" => "KDS-HEADING-MARK",
      "bipcarte.kitchen.index.brand" => "KDS-BRAND-MARK",
      "bipcarte.kitchen.index.reconnecting" => "KDS-RECONNECT-MARK",
      "bipcarte.kitchen.index.auto_refresh" => "KDS-AUTO-REFRESH-MARK",
      "bipcarte.kitchen.board.empty.received" => "EMPTY-RECEIVED-MARK",
      "bipcarte.kitchen.board.empty.preparing" => "EMPTY-PREPARING-MARK",
      "bipcarte.kitchen.board.empty.ready" => "EMPTY-READY-MARK",
      "bipcarte.kitchen.board.column_aria.one" => "COUNT-ONE-MARK",
      "bipcarte.kitchen.board.column_aria.other" => "COUNT-OTHER-MARK"
    ) do
      get "/kitchen"

      assert_response :success
      assert_select "title", "KDS-TITLE-MARK"
      assert_select "h1", "KDS-HEADING-MARK"
      assert_select "img.kitchen-logo[alt='KDS-BRAND-MARK']"
      assert_select ".kitchen-connection", text: /KDS-RECONNECT-MARK/
      assert_select ".kitchen-connection", text: /KDS-AUTO-REFRESH-MARK/
      assert_select "#kitchen_column_received p.kitchen-empty", "EMPTY-RECEIVED-MARK"
      assert_select "#kitchen_column_preparing p.kitchen-empty", "EMPTY-PREPARING-MARK"
      assert_select "#kitchen_column_ready p.kitchen-empty", "EMPTY-READY-MARK"
      assert_select "#kitchen_column_received .kitchen-count[aria-label='COUNT-ONE-MARK']"
      assert_select "#kitchen_column_preparing .kitchen-count[aria-label='COUNT-ONE-MARK']"
      assert_select "#kitchen_column_ready .kitchen-count[aria-label='COUNT-ONE-MARK']"
    end
  end

  test "la carte de commande cuisine lit ses boutons, son âge et ses libellés dans i18n" do
    received_order, = create_order
    second_received_order, = create_order
    preparing_order, = create_order(created_at: 7.minutes.ago)
    preparing_order.update_columns(status: "preparing")
    ready_order, = create_order(created_at: 2.hours.ago)
    ready_order.update_columns(status: "ready")
    sign_in_as

    with_translations(
      "bipcarte.kitchen.order_card.transition.preparing" => "BTN-PREPARING-MARK",
      "bipcarte.kitchen.order_card.transition.ready" => "BTN-READY-MARK",
      "bipcarte.kitchen.order_card.transition.served" => "BTN-SERVED-MARK",
      "bipcarte.kitchen.order_card.elapsed.just_now" => "AGE-JUST-NOW-MARK",
      "bipcarte.kitchen.order_card.elapsed.minutes" => "AGE-MINUTES-MARK",
      "bipcarte.kitchen.order_card.elapsed.hours" => "AGE-HOURS-MARK",
      "bipcarte.kitchen.order_round.round_title" => "ROUND-TITLE-MARK",
      "bipcarte.kitchen.order_round.option_with_group" => "OPTION-MARK",
      "bipcarte.kitchen.order_round.note" => "NOTE-MARK",
      "bipcarte.kitchen.order_round.allergens" => "ALLERGENS-MARK",
      "bipcarte.kitchen.order_round.ticket_link" => "TICKET-LINK-MARK",
      "bipcarte.kitchen.board.column_aria.one" => "COUNT-ONE-MARK",
      "bipcarte.kitchen.board.column_aria.other" => "COUNT-OTHER-MARK"
    ) do
      get "/kitchen"

      assert_response :success
      assert_select "#kitchen_order_#{received_order.id} button.kitchen-action-preparing",
        "BTN-PREPARING-MARK"
      assert_select "#kitchen_order_#{preparing_order.id} button.kitchen-action-ready",
        "BTN-READY-MARK"
      assert_select "#kitchen_order_#{ready_order.id} button.kitchen-action-served",
        "BTN-SERVED-MARK"
      assert_select "#kitchen_order_#{received_order.id} .kitchen-age", "AGE-JUST-NOW-MARK"
      assert_select "#kitchen_order_#{preparing_order.id} .kitchen-age", "AGE-MINUTES-MARK"
      assert_select "#kitchen_order_#{ready_order.id} .kitchen-age", "AGE-HOURS-MARK"
      assert_select "#kitchen_order_#{received_order.id} .kitchen-round-title",
        "ROUND-TITLE-MARK"
      assert_select "#kitchen_order_#{received_order.id} .kitchen-option", text: /OPTION-MARK/
      assert_select "#kitchen_order_#{received_order.id} .kitchen-note", "NOTE-MARK"
      assert_select "#kitchen_order_#{received_order.id} .allergens-title", "ALLERGENS-MARK"
      assert_select "#kitchen_order_#{received_order.id} a.ticket-link", "TICKET-LINK-MARK"
      assert_select "#kitchen_column_received .kitchen-count[aria-label='COUNT-OTHER-MARK']"
      assert_select "#kitchen_column_preparing .kitchen-count[aria-label='COUNT-ONE-MARK']"
      assert_select "#kitchen_order_#{second_received_order.id}"
    end
  end

  test "le ticket imprimable lit ses libellés dans i18n" do
    _order, round = create_order
    sign_in_as

    with_translations(
      "bipcarte.kitchen.ticket.title" => "TICKET-TITLE-MARK",
      "bipcarte.kitchen.ticket.back" => "BACK-MARK",
      "bipcarte.kitchen.ticket.print" => "PRINT-MARK",
      "bipcarte.kitchen.ticket.round" => "TICKET-ROUND-MARK",
      "bipcarte.kitchen.ticket.station" => "TICKET-STATION-MARK",
      "bipcarte.kitchen.ticket.note" => "TICKET-NOTE-MARK",
      "bipcarte.kitchen.ticket.allergens" => "TICKET-ALLERGENS-MARK",
      "bipcarte.kitchen.ticket.payment" => "PAYMENT-MARK",
      "bipcarte.kitchen.order_round.option_with_group" => "TICKET-OPTION-MARK"
    ) do
      get "/kitchen/tickets/#{round.id}?station=cuisine"

      assert_response :success
      assert_select "title", "TICKET-TITLE-MARK"
      assert_select ".print-toolbar a", "BACK-MARK"
      assert_select ".print-toolbar button.print-button", "PRINT-MARK"
      assert_select ".ticket-round", "TICKET-ROUND-MARK"
      assert_select ".ticket-station", "TICKET-STATION-MARK"
      assert_select ".ticket-note", "TICKET-NOTE-MARK"
      assert_select ".ticket-options li", text: /TICKET-OPTION-MARK/
      assert_select ".ticket-allergens .allergens-title", "TICKET-ALLERGENS-MARK"
      assert_select ".ticket-payment", "PAYMENT-MARK"
    end
  end

  test "le ticket d'un poste vide lit son message dans i18n" do
    _order, round = create_order
    sign_in_as

    with_translations("bipcarte.kitchen.ticket.empty" => "EMPTY-TICKET-MARK") do
      get "/kitchen/tickets/#{round.id}?station=bar"

      assert_response :success
      assert_select ".ticket-empty", "EMPTY-TICKET-MARK"
    end
  end

  test "l'écran d'affichage lit son titre, son en-tête et ses textes dans i18n" do
    with_translations("bipcarte.display.index.title" => "DISPLAY-TITLE-MARK",
      "bipcarte.display.index.heading" => "DISPLAY-HEADING-MARK",
      "bipcarte.display.index.brand" => "DISPLAY-BRAND-MARK",
      "bipcarte.display.index.subtitle" => "DISPLAY-SUBTITLE-MARK",
      "bipcarte.display.index.tagline" => "DISPLAY-TAGLINE-MARK",
      "bipcarte.display.ready_orders.empty" => "DISPLAY-EMPTY-MARK") do
      get "/display"

      assert_response :success
      assert_select "title", "DISPLAY-TITLE-MARK"
      assert_select "h1", "DISPLAY-HEADING-MARK"
      assert_select ".display-brand", "DISPLAY-BRAND-MARK"
      assert_select ".display-subtitle", "DISPLAY-SUBTITLE-MARK"
      assert_select ".display-footer span" do |spans|
        assert_equal [ "DISPLAY-TAGLINE-MARK", "DISPLAY-BRAND-MARK" ], spans.map { |span| span.text.strip }
      end
      assert_select ".display-empty", "DISPLAY-EMPTY-MARK"
    end
  end

  test "la prise de commande staff lit ses libellés dans i18n" do
    group = @kebab.option_groups.create!(name: "Taille", required: true, min_sel: 1, max_sel: 1, position: 0)
    option = group.options.create!(name: "Normal", price_delta_cents: 0, position: 0)
    sign_in_as

    with_translations(
      "bipcarte.staff.orders.new.title" => "STAFF-TITLE-MARK",
      "bipcarte.staff.orders.new.heading" => "STAFF-HEADING-MARK",
      "bipcarte.staff.orders.new.nav_label" => "NAV-LABEL-MARK",
      "bipcarte.staff.orders.new.kitchen_link" => "STAFF-KITCHEN-LINK-MARK",
      "bipcarte.staff.orders.new.recap_label" => "RECAP-LABEL-MARK",
      "bipcarte.staff.orders.new.recap_heading" => "RECAP-HEADING-MARK",
      "bipcarte.staff.orders.new.cart_empty" => "CART-EMPTY-MARK",
      "bipcarte.staff.orders.new.line_note" => "LINE-NOTE-MARK",
      "bipcarte.staff.orders.new.decrement" => "DECREMENT-MARK",
      "bipcarte.staff.orders.new.increment" => "INCREMENT-MARK",
      "bipcarte.staff.orders.new.remove" => "REMOVE-MARK",
      "bipcarte.staff.orders.new.total" => "TOTAL-MARK",
      "bipcarte.staff.orders.new.table_label" => "TABLE-LABEL-MARK",
      "bipcarte.staff.orders.new.table_prompt" => "TABLE-PROMPT-MARK",
      "bipcarte.staff.orders.new.submit" => "SUBMIT-MARK",
      "bipcarte.staff.orders.new.menu_label" => "MENU-LABEL-MARK",
      "bipcarte.staff.orders.new.menu_heading" => "MENU-HEADING-MARK",
      "bipcarte.staff.orders.new.required_suffix" => " (REQUIRED-MARK)",
      "bipcarte.staff.orders.new.note_label" => "NOTE-LABEL-MARK",
      "bipcarte.staff.orders.new.qty_label" => "QTY-LABEL-MARK",
      "bipcarte.staff.orders.new.add_to_cart" => "ADD-TO-CART-MARK"
    ) do
      get "/staff"

      assert_response :success
      assert_select "title", "STAFF-TITLE-MARK"
      assert_select "h1", "STAFF-HEADING-MARK"
      assert_select "nav.staff-nav[aria-label='NAV-LABEL-MARK']"
      assert_select "a.staff-link", "STAFF-KITCHEN-LINK-MARK"
      assert_select "section#staff-cart[aria-label='RECAP-LABEL-MARK']"
      assert_select "#staff-cart h2", "RECAP-HEADING-MARK"
      assert_select ".staff-cart-empty", "CART-EMPTY-MARK"
      assert_select "section.staff-menu[aria-label='MENU-LABEL-MARK']"
      assert_select ".staff-menu h2", "MENU-HEADING-MARK"
      assert_select "select[name='table_id'] option", text: "TABLE-PROMPT-MARK"
      assert_select "button.staff-submit", "SUBMIT-MARK"
      assert_select ".option-group-required", "(REQUIRED-MARK)"
      assert_select "label[for='staff-note-#{@kebab.id}']", "NOTE-LABEL-MARK"
      assert_select "label[for='staff-qty-#{@kebab.id}']", "QTY-LABEL-MARK"
      assert_select "button[type='submit']", "ADD-TO-CART-MARK"

      post "/staff/cart_items",
        params: { line: { menu_item_id: @kebab.id, qty: 2, note: "Sans oignons", options: { group.id => option.id } } }
      get "/staff"

      assert_response :success
      assert_select ".staff-cart-line-note", "LINE-NOTE-MARK"
      assert_select "button.staff-qty-button[aria-label='DECREMENT-MARK']"
      assert_select "button.staff-qty-button[aria-label='INCREMENT-MARK']"
      assert_select "button.staff-remove-button", "REMOVE-MARK"
      assert_select ".staff-cart-total", text: /TOTAL-MARK/
      assert_select "label[for='staff_table_id']", "TABLE-LABEL-MARK"
    end
  end

  test "la confirmation staff lit ses libellés dans i18n" do
    order, = create_order
    sign_in_as

    with_translations(
      "bipcarte.staff.orders.confirmation.title" => "CONF-TITLE-MARK",
      "bipcarte.staff.orders.confirmation.sent" => "SENT-MARK",
      "bipcarte.staff.orders.confirmation.ticket_aria" => "TICKET-ARIA-MARK",
      "bipcarte.staff.orders.confirmation.payment" => "PAYMENT-MARK",
      "bipcarte.staff.orders.confirmation.announce" => "ANNOUNCE-MARK",
      "bipcarte.staff.orders.confirmation.recap_aria" => "RECAP-ARIA-MARK",
      "bipcarte.staff.orders.confirmation.recap_heading" => "RECAP-HEADING-MARK",
      "bipcarte.staff.orders.confirmation.note" => "CONF-NOTE-MARK",
      "bipcarte.staff.orders.confirmation.actions_aria" => "ACTIONS-ARIA-MARK",
      "bipcarte.staff.orders.confirmation.new_order" => "NEW-ORDER-MARK",
      "bipcarte.staff.orders.confirmation.kitchen_link" => "KITCHEN-LINK-MARK"
    ) do
      get "/staff/orders/#{order.id}/confirmation"

      assert_response :success
      assert_select "title", "CONF-TITLE-MARK"
      assert_select ".confirmation-kicker", "SENT-MARK"
      assert_select ".confirmation-ticket-number[aria-label='TICKET-ARIA-MARK']"
      assert_select ".confirmation-payment-note", "PAYMENT-MARK"
      assert_select ".staff-announce", "ANNOUNCE-MARK"
      assert_select "section.staff-confirmation-recap[aria-label='RECAP-ARIA-MARK']"
      assert_select ".staff-confirmation-recap h2", "RECAP-HEADING-MARK"
      assert_select ".staff-confirmation-recap li", text: /CONF-NOTE-MARK/
      assert_select "nav.staff-confirmation-actions[aria-label='ACTIONS-ARIA-MARK']"
      assert_select ".staff-confirmation-actions a", "NEW-ORDER-MARK"
      assert_select ".staff-confirmation-actions a", "KITCHEN-LINK-MARK"
    end
  end

  private
    def with_translations(overrides)
      originals = overrides.to_h { |key, _| [ key, I18n.t(key) ] }
      store_translations(overrides)
      yield
    ensure
      store_translations(originals) if originals
    end

    def store_translations(flat)
      nested = flat.each_with_object({}) do |(key, value), hash|
        *parents, leaf = key.split(".")
        parents.reduce(hash) { |acc, part| acc[part] ||= {} }[leaf] = value
      end
      I18n.backend.store_translations(:"fr-FR", nested)
    end
end
