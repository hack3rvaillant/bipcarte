require "application_system_test_case"

# Parcours cuisine avec JavaScript (Stimulus) :
# - sonnerie sur nouvelle commande, uniquement après un premier geste utilisateur
#   (politique autoplay des navigateurs) ;
# - repli polling : si le WebSocket Turbo Streams n'est pas connecté, l'écran se
#   recharge tout seul après ~3 s.
class KitchenBellJsTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1024, 768 ]

  setup do
    @restaurant = restaurants(:bipcarte)
    @table = @restaurant.tables.create!(label: "Table 7", token: "js-kitchen-token-7")
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @kebab = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850, station: "cuisine")
    @order = @restaurant.orders.create!(table: @table)
    round = @order.order_rounds.create!
    round.order_items.create!(menu_item: @kebab, name_snapshot: "Kebab classique", unit_price_cents: 850, qty: 1,
      station: "cuisine")
  end

  test "la sonnerie ne joue qu'après un premier geste utilisateur" do
    ui_sign_in_as_admin
    visit "/kitchen"

    assert_selector "main[data-controller='kitchen']"
    assert_selector "#kitchen_board[data-kitchen-target='board']"
    assert_selector "audio[data-kitchen-target='audio'][src*='bell']", visible: false
    assert_no_selector "main[data-kitchen-bell-rung='true']"

    append_order_card(999_999)

    # Avant tout geste : la sonnerie est mise en attente, pas jouée.
    assert_selector "main[data-kitchen-bell-pending='true']"
    assert_no_selector "main[data-kitchen-bell-rung='true']"

    find("h1").click
    assert_selector "main[data-kitchen-unlocked='true']"

    append_order_card(1_000_000)

    # Après le geste : la sonnerie joue sur la nouvelle commande.
    assert_selector "main[data-kitchen-bell-rung='true']"
  end

  test "une commande arrivée avant le premier geste sonne au déverrouillage" do
    ui_sign_in_as_admin
    visit "/kitchen"

    append_order_card(888_888)

    assert_selector "main[data-kitchen-bell-pending='true']"
    assert_no_selector "main[data-kitchen-bell-rung='true']"

    find("h1").click
    assert_selector "main[data-kitchen-unlocked='true']"
    assert_selector "main[data-kitchen-bell-rung='true']"
    assert_no_selector "main[data-kitchen-bell-pending='true']"
  end

  test "repli polling : sans WebSocket connecté l'écran se recharge après ~3 s" do
    ui_sign_in_as_admin
    visit "/kitchen"

    assert_selector "turbo-cable-stream-source", visible: false
    execute_script <<~JS
      window.__pollMarker = "alive";
      const source = document.querySelector("turbo-cable-stream-source");
      if (source) source.removeAttribute("connected");
    JS

    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 8
    reloaded = false
    while Process.clock_gettime(Process::CLOCK_MONOTONIC) < deadline
      reloaded = page.evaluate_script("window.__pollMarker === undefined")
      break if reloaded

      sleep 0.25
    end

    assert reloaded, "l'écran cuisine doit se recharger quand le WebSocket n'est pas connecté"
  end

  private
    def ui_sign_in_as_admin
      visit "/admin/login"
      fill_in "Email", with: users(:admin).email_address
      fill_in "Mot de passe", with: AuthenticationHelper::TEST_PASSWORD
      click_button "Se connecter"
      assert_current_path "/admin"
    end

    def append_order_card(order_id)
      execute_script <<~JS
        const board = document.getElementById("kitchen_board");
        const card = document.createElement("article");
        card.className = "kitchen-card";
        card.dataset.kitchenOrderId = "#{order_id}";
        card.textContent = "Nouvelle commande";
        board.appendChild(card);
      JS
    end
end
