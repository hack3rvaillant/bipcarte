require "application_system_test_case"

class AdminMenuTest < ApplicationSystemTestCase
  setup do
    @restaurant = restaurants(:bipcarte)
  end

  test "le gérant crée, modifie, réordonne et supprime sa carte" do
    ui_sign_in_as_admin
    click_link "Carte"
    assert_current_path "/admin/menu"
    assert_selector "h1", text: "Carte"

    # Créer une catégorie
    click_link "Nouvelle catégorie"
    fill_in "Nom", with: "Burgers"
    click_button "Créer la catégorie"
    assert_current_path "/admin/menu"
    assert_text "Catégorie « Burgers » créée."
    categorie = @restaurant.categories.find_by!(name: "Burgers")
    assert_selector "section#category_#{categorie.id}", text: "Burgers"

    # Créer un plat complet : prix en euros, kcal, labels, allergènes, poste, photo
    within("#category_#{categorie.id}") { click_link "Ajouter un plat" }
    assert_current_path "/admin/menu_items/new", ignore_query: true
    fill_in "Nom", with: "Burger maison"
    fill_in "Description", with: "Bœuf, cheddar, salade"
    fill_in "Prix TTC (€)", with: "9,50"
    fill_in "Calories (kcal)", with: "650"
    check "Vegan"
    check "Gluten"
    check "Lait"
    choose "Cuisine"
    attach_file "Photo", Rails.root.join("test/fixtures/files/plat.jpg")
    click_button "Créer le plat"
    assert_current_path "/admin/menu"
    assert_text "Plat « Burger maison » créé."
    plat = @restaurant.menu_items.find_by!(name: "Burger maison")
    assert_equal 950, plat.price_cents
    assert plat.photo.attached?
    within("#menu_item_#{plat.id}") do
      assert_text "Burger maison"
      assert_text "9,50"
      assert_text "Épuisé", count: 0
    end

    # Modifier le prix
    within("#menu_item_#{plat.id}") { click_link "Modifier" }
    fill_in "Prix TTC (€)", with: "10,00"
    click_button "Enregistrer le plat"
    assert_current_path "/admin/menu"
    assert_text "Plat « Burger maison » modifié."
    within("#menu_item_#{plat.id}") { assert_text "10,00" }

    # Basculer la disponibilité (épuisé puis remis en vente)
    within("#menu_item_#{plat.id}") { click_button "Marquer épuisé" }
    within("#menu_item_#{plat.id}") { assert_text "Épuisé" }
    within("#menu_item_#{plat.id}") { click_button "Remettre en vente" }
    within("#menu_item_#{plat.id}") { assert_no_text "Épuisé" }

    # Deuxième plat puis réordonnancement (le deuxième monte au-dessus du premier)
    within("#category_#{categorie.id}") { click_link "Ajouter un plat" }
    fill_in "Nom", with: "Frites"
    fill_in "Prix TTC (€)", with: "3,50"
    click_button "Créer le plat"
    assert_current_path "/admin/menu"
    frites = @restaurant.menu_items.find_by!(name: "Frites")
    assert_operator frites.position, :>, plat.reload.position
    within("#menu_item_#{frites.id}") { click_button "Monter" }
    assert_operator frites.reload.position, :<, plat.reload.position
    assert_operator page.body.index("Frites"), :<, page.body.index("Burger maison"), "ordre réaffiché après réordonnancement"

    # Suppression d'un plat déjà commandé : refus propre avec message
    commande = @restaurant.orders.create!(table: @restaurant.tables.create!(label: "Table 1"))
    round = commande.order_rounds.create!
    round.order_items.create!(menu_item: plat, name_snapshot: plat.name, unit_price_cents: plat.price_cents, qty: 1)
    within("#menu_item_#{plat.id}") { click_button "Supprimer" }
    assert_current_path "/admin/menu"
    assert_text "a déjà été commandé"
    assert MenuItem.exists?(plat.id)

    # Suppression d'une catégorie qui contient des plats : refus propre
    within("#category_#{categorie.id}") { click_button "Supprimer la catégorie" }
    assert_text "contient des plats"
    assert Category.exists?(categorie.id)

    # Supprimer le plat libre
    within("#menu_item_#{frites.id}") { click_button "Supprimer" }
    assert_text "Plat supprimé."
    assert_not MenuItem.exists?(frites.id)

    # Supprimer une catégorie vide
    click_link "Nouvelle catégorie"
    fill_in "Nom", with: "Desserts"
    click_button "Créer la catégorie"
    desserts = @restaurant.categories.find_by!(name: "Desserts")
    within("#category_#{desserts.id}") { click_button "Supprimer la catégorie" }
    assert_text "Catégorie supprimée."
    assert_not Category.exists?(desserts.id)

    # Déconnexion : la carte redevient inaccessible
    click_button "Déconnexion"
    assert_current_path "/admin/login"
    visit "/admin/menu"
    assert_current_path "/admin/login"
  end

  test "suppression de la photo depuis la fiche du plat" do
    ui_sign_in_as_admin
    categorie = @restaurant.categories.create!(name: "Burgers")
    plat = @restaurant.menu_items.create!(category: categorie, name: "Burger photo", price_cents: 950,
      station: "cuisine", available: true)
    plat.photo.attach(io: File.open(file_fixture("plat.jpg")), filename: "plat.jpg", content_type: "image/jpeg")

    visit edit_admin_menu_item_path(plat)
    assert_selector "img[alt='Photo actuelle : Burger photo']"

    click_button "Supprimer la photo"
    assert_current_path "/admin/menu"
    assert_text "Photo supprimée."
    assert_not plat.reload.photo.attached?
  end
end
