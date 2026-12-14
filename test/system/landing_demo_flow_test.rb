require "application_system_test_case"

class LandingDemoFlowTest < ApplicationSystemTestCase
  test "parcours mobile : demander une démo depuis la landing" do
    visit "/"

    assert_selector "h1", text: "Vos clients commandent depuis leur table."
    click_link "Je veux une démo", match: :first

    fill_in "Nom du restaurant", with: "Kebab du Coin"
    fill_in "Ville", with: "Saint-Médard-en-Jalles"
    fill_in "Téléphone ou e-mail", with: "06 12 34 56 78"
    fill_in "Votre message (facultatif)", with: "15 tables"
    find("input[name='demo_request[consent]']").check
    click_button "Envoyer ma demande de démo"

    assert_text "Merci ! Votre demande est bien enregistrée."
    assert_equal 1, DemoRequest.count
    demo_request = DemoRequest.last
    assert_equal "Kebab du Coin", demo_request.restaurant_name
    assert_equal "Saint-Médard-en-Jalles", demo_request.city
  end

  test "second parcours : erreurs affichées puis succès après correction" do
    visit "/"
    click_link "Je veux une démo", match: :first
    click_button "Envoyer ma demande de démo"

    assert_text "Merci de corriger les champs ci-dessous."
    assert_text "Indiquez le nom de votre restaurant."
    assert_text "Indiquez votre ville."
    assert_text "Indiquez un téléphone ou un e-mail pour que l'on vous recontacte."
    assert_text "Merci de cocher la case pour que nous puissions vous recontacter."
    assert_equal 0, DemoRequest.count

    fill_in "Nom du restaurant", with: "Pizza du Parc"
    fill_in "Ville", with: "Bordeaux"
    fill_in "Téléphone ou e-mail", with: "contact@monresto.fr"
    find("input[name='demo_request[consent]']").check
    click_button "Envoyer ma demande de démo"

    assert_text "Merci ! Votre demande est bien enregistrée."
    assert_equal 1, DemoRequest.count
  end

  test "honeypot rempli : succès affiché, aucune demande créée" do
    visit "/"
    click_link "Je veux une démo", match: :first

    fill_in "Nom du restaurant", with: "Kebab du Coin"
    fill_in "Ville", with: "Saint-Médard-en-Jalles"
    fill_in "Téléphone ou e-mail", with: "06 12 34 56 78"
    find("input[name='demo_request[consent]']").check
    find("input[name='demo_request[site_web]']", visible: :all).set("https://spam.example")
    click_button "Envoyer ma demande de démo"

    assert_text "Merci ! Votre demande est bien enregistrée."
    assert_equal 0, DemoRequest.count
  end
end
