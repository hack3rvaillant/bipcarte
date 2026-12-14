require "test_helper"

class CustomerOrdersControllerTest < ActionDispatch::IntegrationTest
  test "GET /r/:slug/o/:order_id rend le suivi de commande" do
    get "/r/bipcarte/o/42"

    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "main[data-slug=?][data-order-id=?]", "bipcarte", "42"
    assert_select "h1", "Suivi de commande"
    assert_select "title", /Suivi de commande/
  end

  test "le suivi affiche l'en-tête collant, le numéro géant, les 3 étapes et la mention comptoir" do
    get "/r/bipcarte/o/42"

    assert_response :success
    assert_select ".bip-tracking-head .bip-order-number", "#042"
    assert_select ".bip-tracking-head .bip-order-number[aria-live='polite']"
    assert_select ".bip-tracking-head .bip-status-pill--received", "Reçue"
    assert_select "ol.bip-steps[aria-label]" do
      assert_select "li.bip-step", count: 3
      assert_select "li.bip-step--current", text: "Reçue"
      assert_select "li.bip-step", text: "En préparation"
      assert_select "li.bip-step", text: "Prête"
    end
    assert_select ".bip-pay-note", text: /comptoir/
    assert_select ".bip-ready-banner[role='alert'][hidden]", text: /C'est prêt/
    assert_select ".bip-btn", text: /Ajouter/
  end

  test "le numéro de commande est complété sur 3 chiffres sans altérer les identifiants non numériques" do
    get "/r/bipcarte/o/7"
    assert_select ".bip-order-number", "#007"

    get "/r/bipcarte/o/abcd"
    assert_select ".bip-order-number", "#abcd"
  end

  test "l'identifiant de commande est transmis à la vue" do
    get "/r/kebab-du-coin/o/9876"

    assert_response :success
    assert_select "main[data-order-id=?]", "9876"
    assert_select "main[data-slug=?]", "kebab-du-coin"
    assert_select ".bip-order-number", "#9876"
  end

  test "une route de suivi sans identifiant ne correspond à aucune page" do
    get "/r/bipcarte/o"
    assert_response :not_found
  end
end
