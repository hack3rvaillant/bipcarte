require "application_system_test_case"

# Comportements JS de l'écran cuisine (COM-54) : bandeau de reconnexion et
# flash des nouvelles cartes, sans toucher à la sonnerie ni au repli polling.
class KitchenKdsScreenJsTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1280, 900 ]

  setup do
    @restaurant = restaurants(:bipcarte)
    @table = @restaurant.tables.create!(label: "Table 7", token: "js-kds-token-7")
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850,
      station: "cuisine")
    @order = @restaurant.orders.create!(table: @table)
    round = @order.order_rounds.create!
    round.order_items.create!(menu_item: @kebab, name_snapshot: "Kebab classique", unit_price_cents: 850,
      qty: 1, station: "cuisine")
  end

  test "le bandeau de reconnexion suit l'état du WebSocket" do
    ui_sign_in_as_admin
    visit "/kitchen"

    # Sans WebSocket connecté (cas du repli polling), le bandeau est visible.
    execute_script <<~JS
      const source = document.querySelector("turbo-cable-stream-source");
      if (source) source.setAttribute("connected", "");
    JS

    assert_selector ".kitchen-connection", visible: :hidden, wait: 2

    execute_script <<~JS
      const source = document.querySelector("turbo-cable-stream-source");
      if (source) source.removeAttribute("connected");
    JS

    assert_selector ".kitchen-connection", visible: true, text: /Reconnexion/, wait: 2
  end

  test "une carte ajoutée par le board reçoit le flash 2 s" do
    ui_sign_in_as_admin
    visit "/kitchen"

    execute_script <<~JS
      const board = document.getElementById("kitchen_board");
      const card = document.createElement("article");
      card.className = "kitchen-card";
      card.dataset.kitchenOrderId = "777777";
      card.textContent = "Nouvelle commande";
      board.appendChild(card);
    JS

    assert_selector "article.kitchen-card--fresh[data-kitchen-order-id='777777']", wait: 2
  end

  private
    def ui_sign_in_as_admin
      visit "/admin/login"
      fill_in "Email", with: users(:admin).email_address
      fill_in "Mot de passe", with: AuthenticationHelper::TEST_PASSWORD
      click_button "Se connecter"
      assert_current_path "/admin"
    end
end
