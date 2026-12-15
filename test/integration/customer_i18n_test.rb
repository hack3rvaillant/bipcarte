require "test_helper"

# COM-98 : les textes du parcours client (carte, suivi, confirmation, 404, statuts)
# sont servis par config/locales/fr-FR.yml, sans changer un seul libellé affiché.
class CustomerI18nTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    @table = @restaurant.tables.create!(label: "Table 7", token: "table-i18n-98", active: true)
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @item = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850,
      kcal: 620, labels: %w[halal], allergens: %w[gluten], station: "cuisine", position: 0, available: true)
    @order = @restaurant.orders.create!(table: @table)
  end

  test "les libellés de statut de commande viennent des clés i18n fr-FR" do
    assert_equal "Reçue", I18n.t("bipcarte.orders.statuses.received")
    assert_equal "En préparation", I18n.t("bipcarte.orders.statuses.preparing")
    assert_equal "Prête", I18n.t("bipcarte.orders.statuses.ready")
    assert_equal "Servie", I18n.t("bipcarte.orders.statuses.served")
    assert_equal "À emporter", I18n.t("bipcarte.orders.takeaway")

    assert_equal I18n.t("bipcarte.orders.statuses.received"), @order.status_label
    @order.transition_to!("preparing", actor: "staff")
    assert_equal I18n.t("bipcarte.orders.statuses.preparing"), @order.status_label
    @order.transition_to!("ready", actor: "staff")
    assert_equal I18n.t("bipcarte.orders.statuses.ready"), @order.status_label
    @order.transition_to!("served", actor: "staff")
    assert_equal I18n.t("bipcarte.orders.statuses.served"), @order.status_label
  end

  test "la carte client rend ses textes depuis les clés i18n fr-FR" do
    get "/r/bipcarte/t/table-i18n-98"

    assert_response :success
    assert_select "title", I18n.t("bipcarte.customer.menus.show.title")
    assert_select ".menu-kicker", I18n.t("bipcarte.customer.menus.show.heading")
    assert_select "h1", "Kebab du Coin"
    assert_select ".menu-brand-motto", I18n.t("bipcarte.customer.menus.show.brand_motto")
    assert_select "nav[aria-label=?]", I18n.t("bipcarte.customer.menus.show.categories_label")
    assert_select ".item-kcal-summary", I18n.t("bipcarte.customer.menus.show.kcal", kcal: 620)
    assert_select ".item-price", "8,50 €"
    assert_select ".item-allergens", /#{Regexp.escape(I18n.t("bipcarte.customer.menus.show.allergens"))}/
    assert_select "ul.item-labels[aria-label=?]", I18n.t("bipcarte.customer.menus.show.labels_label")
    assert_select "button.add-button", text: I18n.t("bipcarte.customer.menus.show.add")
    assert_select "label[for='note-#{@item.id}']", text: I18n.t("bipcarte.customer.menus.show.note_label")
    assert_select "button", text: I18n.t("bipcarte.customer.menus.show.close")
    assert_select "button", text: I18n.t("bipcarte.customer.menus.show.add_to_cart")
    assert_select ".cart-toggle[aria-label=?]", I18n.t("bipcarte.customer.menus.show.cart_toggle_aria_label")
    assert_select ".cart-toggle", text: /#{Regexp.escape(I18n.t("bipcarte.customer.menus.show.cart_toggle"))}/
    assert_select ".cart-empty p", I18n.t("bipcarte.customer.menus.show.cart_empty")
    assert_select ".cart-empty button", I18n.t("bipcarte.customer.menus.show.cart_empty_action")
    assert_select ".cart-payment-note", I18n.t("bipcarte.customer.menus.show.cart_payment_note")
    assert_select "button.cart-submit", text: I18n.t("bipcarte.customer.menus.show.submit")
  end

  test "la carte client rend l'état vide des allergènes depuis i18n" do
    @item.update!(allergens: [])

    get "/r/bipcarte/t/table-i18n-98"

    assert_response :success
    assert_select ".item-allergens", /#{Regexp.escape(I18n.t("bipcarte.customer.menus.show.no_allergens"))}/
  end

  test "la carte client annonce les commandes en cours avec les clés i18n" do
    get "/r/bipcarte/t/table-i18n-98"

    assert_response :success
    assert_select ".active-orders[aria-label=?]", I18n.t("bipcarte.customer.menus.show.active_orders_label")
    assert_select ".active-orders h2", I18n.t("bipcarte.customer.menus.show.active_orders_heading")
  end

  test "le mode ajout à une commande en cours rend ses textes depuis i18n" do
    get "/r/bipcarte/t/table-i18n-98?order_id=#{@order.id}"

    assert_response :success
    assert_select ".add-mode-banner[aria-label=?]", I18n.t("bipcarte.customer.menus.show.add_mode_label")
    assert_select ".add-mode-banner p", /\A#{Regexp.escape(I18n.t("bipcarte.customer.menus.show.add_mode_prefix"))}\s+#{Regexp.escape(@order.ticket_label)}\s+#{Regexp.escape(I18n.t("bipcarte.customer.menus.show.add_mode_suffix"))}\z/
    assert_select ".add-mode-banner a", I18n.t("bipcarte.customer.menus.show.view_tracking")
    assert_select "button.cart-submit", text: I18n.t("bipcarte.customer.menus.show.submit_add_round")
  end

  test "les écrans not_found de la carte et du suivi rendent leurs textes depuis i18n" do
    get "/r/inconnu/t/table-i18n-98"

    assert_response :not_found
    assert_select "title", I18n.t("bipcarte.customer.menus.not_found.title")
    assert_select ".not-found-code", I18n.t("bipcarte.customer.menus.not_found.code")
    assert_select "h1", I18n.t("bipcarte.customer.menus.not_found.heading")
    assert_select "main p", I18n.t("bipcarte.customer.menus.not_found.body")
    assert_select "button[data-action='rescan#again']", I18n.t("bipcarte.customer.menus.not_found.rescan")
    assert_select "a[href='/']", I18n.t("bipcarte.customer.menus.not_found.home")

    autre = Restaurant.create!(name: "Autre", slug: "autre-resto")
    get "/r/#{autre.slug}/o/#{@order.id}"

    assert_response :not_found
    assert_select "title", I18n.t("bipcarte.customer.orders.not_found_page.title")
    assert_select "h1", I18n.t("bipcarte.customer.orders.not_found_page.heading")
    assert_select ".order-error-text", I18n.t("bipcarte.customer.orders.not_found_page.body")
    assert_select "a.order-retry-button", text: I18n.t("bipcarte.customer.orders.not_found_page.home")
    assert_select "a.order-secondary-link", text: I18n.t("bipcarte.customer.orders.not_found_page.retry")
  end

  test "l'écran de confirmation rend ses textes depuis i18n" do
    get "/r/bipcarte/o/#{@order.id}/confirmation"

    assert_response :success
    assert_select "title", I18n.t("bipcarte.customer.orders.confirmation.title", ticket: @order.ticket_label)
    assert_select ".confirmation-kicker", I18n.t("bipcarte.customer.orders.confirmation.kicker")
    assert_select ".confirmation-ticket-number[aria-label=?]",
                  I18n.t("bipcarte.customer.orders.confirmation.order_number_label"), @order.ticket_label
    assert_select ".confirmation-tagline", I18n.t("bipcarte.customer.orders.confirmation.tagline")
    assert_select ".confirmation-payment-note", I18n.t("bipcarte.customer.orders.confirmation.payment_note")
    assert_select ".confirmation-link", I18n.t("bipcarte.customer.orders.confirmation.view_tracking")
  end

  test "l'écran de suivi rend ses textes depuis i18n" do
    get "/r/bipcarte/o/#{@order.id}"

    assert_response :success
    assert_select "title", I18n.t("bipcarte.customer.orders.show.title")
    assert_select "h1", I18n.t("bipcarte.customer.orders.show.heading")
    assert_select ".order-ticket-label[aria-label=?]",
                  I18n.t("bipcarte.customer.orders.show.order_number_label"), @order.ticket_label
    assert_select ".order-payment-note", /#{Regexp.escape(I18n.t("bipcarte.customer.orders.show.payment_note"))}/
    assert_select "a.order-add-button", I18n.t("bipcarte.customer.orders.show.add_item")
    assert_select ".order-add-hint", I18n.t("bipcarte.customer.orders.show.add_hint")
    assert_select ".order-status", I18n.t("bipcarte.orders.statuses.received")
    assert_select ".order-skeleton .order-visually-hidden", I18n.t("bipcarte.orders.tracking_skeleton_component.loading")
    assert_select ".order-network-text", I18n.t("bipcarte.orders.tracking_network_banner_component.offline")
    assert_select ".order-network-banner button", I18n.t("bipcarte.orders.tracking_network_banner_component.retry")
  end

  test "la bannière commande prête et le bouton d'activation viennent d'i18n" do
    @order.transition_to!("preparing", actor: "staff")
    @order.transition_to!("ready", actor: "staff")

    get "/r/bipcarte/o/#{@order.id}"

    assert_response :success
    assert_select "button.ready-alert-unlock", I18n.t("bipcarte.customer.orders.show.enable_alerts")
    assert_select ".ready-banner-kicker", I18n.t("bipcarte.orders.ready_banner_component.kicker")
    assert_select ".ready-banner-title",
                  I18n.t("bipcarte.orders.ready_banner_component.title", ticket: @order.ticket_label)
    assert_select ".ready-banner-payment", I18n.t("bipcarte.orders.ready_banner_component.payment_note")
    assert_select "button.ready-banner-dismiss", I18n.t("bipcarte.orders.ready_banner_component.dismiss")
  end

  test "l'écran de suivi servi rend ses textes depuis i18n" do
    %w[preparing ready served].each { |status| @order.transition_to!(status, actor: "staff") }

    get "/r/bipcarte/o/#{@order.id}"

    assert_response :success
    assert_select ".order-served[aria-label=?]", I18n.t("bipcarte.customer.orders.show.served_label")
    assert_select ".order-served-text", I18n.t("bipcarte.customer.orders.show.served_text")
    assert_select "a.order-back-link", I18n.t("bipcarte.customer.orders.show.order_another")
    assert_select ".order-served-message", I18n.t("bipcarte.orders.status_component.served_message")
    assert_select ".order-status", I18n.t("bipcarte.orders.statuses.served")
  end

  test "le récapitulatif de commande rend ses textes depuis i18n" do
    round = @order.order_rounds.create!
    round.order_items.create!(menu_item: @item, name_snapshot: "Kebab classique",
                              unit_price_cents: 850, qty: 1, station: "cuisine", note: "Sans oignons")
    second_round = @order.order_rounds.create!(round_number: 2)
    second_round.order_items.create!(menu_item: @item, name_snapshot: "Kebab classique",
                                     unit_price_cents: 850, qty: 1, station: "cuisine")

    get "/r/bipcarte/o/#{@order.id}"

    assert_response :success
    assert_select ".order-recap[aria-label=?]", I18n.t("bipcarte.orders.recap_component.section_label")
    assert_select ".order-recap h2", I18n.t("bipcarte.orders.recap_component.heading")
    assert_select ".order-round-title", I18n.t("bipcarte.orders.recap_component.round_title", number: 1)
    assert_select ".order-round-tag", I18n.t("bipcarte.orders.recap_component.round_tag", number: 1)
    assert_select ".order-recap-note", I18n.t("bipcarte.orders.recap_component.note", note: "Sans oignons")
    assert_select ".order-recap-total", /#{Regexp.escape(I18n.t("bipcarte.orders.recap_component.total_ttc"))}/
  end
end
