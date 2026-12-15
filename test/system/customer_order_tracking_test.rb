require "application_system_test_case"

class CustomerOrderTrackingTest < ApplicationSystemTestCase
  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    @table = @restaurant.tables.create!(label: "Table 7", token: "table-12-abc123", active: true)
  end

  test "le client suit sa commande depuis l'URL de suivi" do
    order = @restaurant.orders.create!(table: @table)

    visit "/r/bipcarte/o/#{order.id}"

    assert_selector "h1", text: "Suivi de commande"
    assert_selector "main[data-slug='bipcarte'][data-order-id='#{order.id}']"
    assert_selector ".order-ticket-label", text: "#001"
    assert_selector ".order-restaurant-name", text: "Kebab du Coin"
    assert_selector ".order-table-label", text: "Table 7"
    assert_selector ".order-status", text: "Reçue"
    assert_selector ".order-tracking-header .order-restaurant-name", text: "Kebab du Coin"
    assert_selector ".order-tracking-header .order-table-label", text: "Table 7"
    assert_selector ".order-status-region[aria-live='polite']"
    assert_selector "li.order-step", count: 3
    assert_text "À régler au comptoir"
    assert_selector "a.order-add-button", text: /Ajouter un plat/
    assert_title "Suivi de commande — Bipcarte"
  end

  test "le suivi suit les changements de statut et propose d'ajouter un tour" do
    order = @restaurant.orders.create!(table: @table)

    visit "/r/bipcarte/o/#{order.id}"
    assert_selector ".order-status", text: "Reçue"

    order.transition_to!("preparing", actor: "staff")
    visit current_path
    assert_selector ".order-status", text: "En préparation"

    order.transition_to!("ready", actor: "staff")
    visit current_path
    assert_selector ".order-status", text: "Prête"

    click_link "Ajouter"
    assert_current_path "/r/bipcarte/t/table-12-abc123?order_id=#{order.id}"
    assert_selector ".add-mode-banner", text: /#{order.ticket_label}/
  end

  test "une commande servie affiche un écran servi / merci" do
    order = @restaurant.orders.create!(table: @table)
    order.transition_to!("preparing", actor: "staff")
    order.transition_to!("ready", actor: "staff")
    order.transition_to!("served", actor: "staff")

    visit "/r/bipcarte/o/#{order.id}"

    assert_selector ".order-status", text: "Servie"
    assert_selector ".order-served-message", text: /merci/i, count: 1
    assert_no_selector "a.order-add-button"
    assert_no_selector "[data-controller='status-poll']"
  end

  test "le client voit la fin de parcours quand la commande est servie" do
    order = @restaurant.orders.create!(table: @table)
    %w[preparing ready served].each { |status| order.transition_to!(status, actor: "staff") }

    visit "/r/bipcarte/o/#{order.id}"

    assert_selector ".order-served-message", text: "Commande servie — merci !"
    assert_selector ".order-status", text: "Servie"
    assert_selector "a.order-back-link", text: "Commander autre chose"
  end

  test "l'écran de confirmation plein écran affiche le numéro en très grand et le mot d'ordre" do
    order = @restaurant.orders.create!(table: @table)

    visit "/r/bipcarte/o/#{order.id}/confirmation"

    assert_selector ".confirmation-ticket-number", text: "#001"
    assert_selector ".confirmation-tagline", text: "Commandez, on vous appelle."
    assert_text "à régler au comptoir"
    assert_selector "a[href='/r/bipcarte/o/#{order.id}']", text: "Voir le suivi"
  end

  test "le suivi affiche la bannière plein écran quand la commande est prête" do
    order = @restaurant.orders.create!(table: @table)
    order.transition_to!("preparing", actor: "staff")
    order.transition_to!("ready", actor: "staff")

    visit "/r/bipcarte/o/#{order.id}"

    assert_selector "main[data-controller~='ready-alert']"
    assert_selector "[data-ready-banner][role='alert'][aria-live='assertive']"
    assert_selector ".ready-banner-title", text: "Commande #{order.ticket_label} prête !"
    assert_selector ".ready-banner-number", text: order.ticket_label
    assert_text "à régler au comptoir"
    assert_button "J'ai compris"
    assert_button "Activer les alertes"
    assert_selector "audio[data-ready-alert-target='audio'][src*='bell']", visible: false
  end

  test "la bannière prête est absente avant le statut prêt et après servie" do
    order = @restaurant.orders.create!(table: @table)

    visit "/r/bipcarte/o/#{order.id}"
    assert_no_selector "[data-ready-banner]"

    order.transition_to!("preparing", actor: "staff")
    visit current_path
    assert_no_selector "[data-ready-banner]"

    order.transition_to!("ready", actor: "staff")
    visit current_path
    assert_selector "[data-ready-banner]"

    order.transition_to!("served", actor: "staff")
    visit current_path
    assert_no_selector "[data-ready-banner]"
    assert_selector ".order-served-message"
    assert_no_button "Activer les alertes"
  end

  test "un slug inconnu renvoie une page 404 avec retour à l'accueil primaire" do
    order = @restaurant.orders.create!(table: @table)

    visit "/r/inconnu/o/#{order.id}"

    assert_selector "h1", text: "Commande introuvable"
    assert_selector "a.order-retry-button.order-retry-button--primary", text: "Retour à l'accueil"
    assert_selector "a.order-secondary-link", text: "Réessayer"
  end
end
