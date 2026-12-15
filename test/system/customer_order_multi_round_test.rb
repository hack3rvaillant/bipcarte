require "application_system_test_case"

# Parcours client complet F06/F18/F07 avec JavaScript : commander → suivi #001 Reçue →
# passage staff en En préparation puis Prête (rechargement) → « Ajouter » → nouvelle
# sélection → envoi ⇒ Tour 2 sur le même ticket, visible sur le suivi et sur /kitchen.
class CustomerOrderMultiRoundTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 390, 844 ]

  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    @table = @restaurant.tables.create!(label: "Table 7", token: "table-12-abc123", active: true)
    @kebabs = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @kebab = @restaurant.menu_items.create!(category: @kebabs, name: "Kebab classique", price_cents: 850,
      station: "cuisine", position: 0)
    @taille = @kebab.option_groups.create!(name: "Taille", required: true, min_sel: 1, max_sel: 1, position: 0)
    @taille.options.create!(name: "Normal", price_delta_cents: 0, position: 0)
    @taille.options.create!(name: "XXL", price_delta_cents: 250, position: 1)
    @eau = @restaurant.menu_items.create!(category: @kebabs, name: "Eau minérale", price_cents: 200,
      station: "bar", position: 1)
    @user = User.create!(email_address: "gerant@bipcarte.fr", password: "Password123!",
      password_confirmation: "Password123!", restaurant: @restaurant)
  end

  def add_item_to_cart(item_id, option_name: nil)
    within "#item-#{item_id}" do
      find("summary").click
      click_button "Ajouter"
    end

    within "#item-sheet-#{item_id}" do
      choose option_name if option_name
      click_button "Ajouter au panier"
    end
  end

  test "commander, suivre les statuts, puis ajouter un Tour 2 visible sur le suivi et en cuisine" do
    visit "/r/bipcarte/t/table-12-abc123"

    add_item_to_cart(@kebab.id, option_name: "Normal")
    find(".cart-toggle").click
    within "#cart-drawer" do
      click_button "Commander"
    end

    assert_selector "main.order-confirmation"
    assert_selector ".confirmation-ticket-number", text: "#001"
    click_link "Voir le suivi"

    order = Order.last
    assert_current_path "/r/bipcarte/o/#{order.id}"
    assert_selector ".order-ticket-label", text: "#001"
    assert_selector ".order-status", text: "Reçue"
    assert_text "À régler au comptoir"

    order.transition_to!("preparing", actor: "staff")
    visit current_path
    assert_selector ".order-status", text: "En préparation"

    order.transition_to!("ready", actor: "staff")
    visit current_path
    assert_selector ".order-status", text: "Prête"
    # F19 : la bannière plein écran « prête » masque la page tant qu'elle n'est pas acquittée.
    assert_selector "[data-ready-banner]"
    click_button "J'ai compris"
    assert_selector "[data-ready-banner]", visible: false

    # Le rate-limit est de 1 commande / 5 s / table : on simule le délai réel écoulé
    # entre la commande initiale et l'ajout du tour suivant (tests dédiés au 429 dans
    # test/requests/order_round_creation_test.rb).
    order.update_column(:created_at, 10.seconds.ago)
    order.order_rounds.update_all(created_at: 10.seconds.ago)

    click_link "Ajouter"
    assert_current_path "/r/bipcarte/t/table-12-abc123?order_id=#{order.id}"
    assert_selector ".add-mode-banner", text: /#{order.ticket_label}/

    add_item_to_cart(@eau.id)
    find(".cart-toggle").click
    within "#cart-drawer" do
      assert_button "Ajouter au tour"
      click_button "Ajouter au tour"
    end

    assert_current_path "/r/bipcarte/o/#{order.id}"
    assert_selector ".order-ticket-label", text: "#001"
    assert_selector ".order-status", text: "Reçue", wait: 5
    assert_selector ".order-round[data-round-number='2'] .order-round-title", text: "Tour 2"
    assert_selector ".order-round[data-round-number='2'] .order-line-name", text: "Eau minérale"

    assert_equal 1, Order.count
    order.reload
    assert_equal 1, order.ticket_number
    assert_equal [ 1, 2 ], order.order_rounds.order(:round_number).pluck(:round_number)

    # Le panier local est vidé après le succès de l'ajout.
    panier_restant = page.evaluate_script(
      "window.sessionStorage.getItem('bipcarte:panier:v1:bipcarte:table-12-abc123')"
    )
    assert_nil panier_restant

    # La cuisine voit le Tour 2 et ses lignes sur le même ticket.
    visit "/admin/login"
    fill_in "Email", with: @user.email_address
    fill_in "Mot de passe", with: "Password123!"
    click_button "Se connecter"
    assert_current_path "/admin"
    visit "/kitchen"

    assert_current_path "/kitchen"
    assert_selector "#kitchen_order_#{order.id} .kitchen-ticket-number", text: "#001"
    assert_selector "#kitchen_order_#{order.id} .kitchen-round[data-round-id='#{order.order_rounds.find_by!(round_number: 2).id}'] .kitchen-round-title", text: /Tour 2/i
    assert_selector "#kitchen_order_#{order.id} .kitchen-round-title", text: /Tour 1/i
    assert_selector "#kitchen_order_#{order.id} .kitchen-line", text: /Eau minérale/
  end
end
