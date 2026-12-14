require "application_system_test_case"

# F26 — parcours du personnel sur /staff (sans JavaScript, formulaires serveur) :
# connexion staff → choix table → ajout d'un plat avec option + note + quantité
# → récapitulatif → envoi → confirmation avec le numéro de commande en grand.
class StaffOrderFlowTest < ApplicationSystemTestCase
  setup do
    @restaurant = restaurants(:bipcarte)
    @table = @restaurant.tables.create!(label: "Table 7", active: true)
    @categories = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @kebab = @restaurant.menu_items.create!(category: @categories, name: "Kebab classique", price_cents: 850,
      description: "Galette, dinde, crudités, sauce.", station: "cuisine", position: 0)

    @taille = @kebab.option_groups.create!(name: "Taille", required: true, min_sel: 1, max_sel: 1, position: 0)
    @taille.options.create!(name: "Normal", price_delta_cents: 0, position: 0)
    @taille.options.create!(name: "XXL", price_delta_cents: 250, position: 1)

    @supplements = @kebab.option_groups.create!(name: "Suppléments", required: false, min_sel: 0, max_sel: 2, position: 1)
    @supplements.options.create!(name: "Cheddar", price_delta_cents: 80, position: 0)
  end

  test "le personnel prend une commande pour un client sans smartphone et annonce le numéro" do
    ui_sign_in_as_admin

    visit "/staff"
    assert_text "Prise de commande"

    within "#staff-item-#{@kebab.id}" do
      choose "XXL"
      check "Cheddar"
      fill_in "staff-note-#{@kebab.id}", with: "Sans oignons"
      fill_in "staff-qty-#{@kebab.id}", with: "2"
      click_button "Ajouter au panier"
    end

    assert_current_path "/staff"
    assert_selector ".staff-cart-line", text: /Kebab classique/
    assert_selector ".staff-cart-line", text: /XXL/
    assert_selector ".staff-cart-line", text: /Sans oignons/
    # (8,50 + 2,50 + 0,80) × 2 = 23,60 €.
    assert_selector ".staff-cart-total", text: /23,60 €/

    # Quantités ± dans le récapitulatif.
    click_button "-"
    assert_selector ".staff-cart-total", text: /11,80 €/
    click_button "+"
    assert_selector ".staff-cart-total", text: /23,60 €/

    select "Table 7", from: "Table"
    click_button "Envoyer la commande"

    order = Order.last
    assert_current_path "/staff/orders/#{order.id}/confirmation"
    assert_selector ".staff-confirmation-ticket-number", text: "#001"
    assert_selector ".staff-confirmation-table", text: "Table 7"
    assert_text "à régler au comptoir"

    assert_equal 1, Order.count
    assert_equal "received", order.status
    assert_equal @table, order.table
    assert_equal 1, order.order_rounds.first.round_number
    item = order.order_rounds.first.order_items.first
    assert_equal 1180, item.unit_price_cents
    assert_equal 2, item.qty
    assert_equal "Sans oignons", item.note
    assert_equal "staff", order.order_events.first.actor
  end

  test "plat épuisé entre l'ajout et l'envoi : 422, panier conservé et aucune commande créée" do
    ui_sign_in_as_admin

    visit "/staff"
    within "#staff-item-#{@kebab.id}" do
      choose "XXL"
      click_button "Ajouter au panier"
    end
    assert_selector ".staff-cart-line", text: /Kebab classique/

    @kebab.update!(available: false)

    select "Table 7", from: "Table"
    click_button "Envoyer la commande"

    assert_selector ".staff-alert", text: /n'est plus disponible/
    assert_selector ".staff-cart-line", text: /Kebab classique/
    assert_equal 0, Order.count
  end
end
