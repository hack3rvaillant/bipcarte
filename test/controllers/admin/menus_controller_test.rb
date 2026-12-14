require "test_helper"
require "active_record/testing/query_assertions"

class AdminMenusControllerTest < ActionDispatch::IntegrationTest
  include ActiveRecord::Assertions::QueryAssertions

  setup do
    @restaurant = restaurants(:bipcarte)
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @item = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850, position: 0)
  end

  test "GET /admin/menu exige une session" do
    get "/admin/menu"

    assert_redirected_to "/admin/login"
  end

  test "la carte admin liste catégories et plats dans l'ordre" do
    sign_in_as
    boissons = @restaurant.categories.create!(name: "Boissons", position: 1)
    @restaurant.menu_items.create!(category: boissons, name: "Coca", price_cents: 250, position: 0, station: "bar")

    get "/admin/menu"

    assert_response :success
    assert_select "h1", "Carte"
    assert_select "section#category_#{@category.id}"
    assert_select "li#menu_item_#{@item.id}", text: /Kebab classique/
    assert_select "li#menu_item_#{@item.id}", text: /8,50/

    corps = response.body
    assert_operator corps.index("Kebabs"), :<, corps.index("Boissons"), "catégories triées par position"
    assert_operator corps.index("Kebab classique"), :<, corps.index("Coca"), "la catégorie porte ses plats"
  end

  test "la carte admin affiche les états épuisé et les actions de ligne" do
    sign_in_as
    epuise = @restaurant.menu_items.create!(category: @category, name: "Kebab épuisé", price_cents: 850, available: false)

    get "/admin/menu"

    assert_response :success
    within = css_select("li#menu_item_#{epuise.id}")
    assert_includes within.text, "Épuisé"
    assert_select "li#menu_item_#{epuise.id} form[action='/admin/menu_items/#{epuise.id}/toggle_available']"
    assert_select "li#menu_item_#{epuise.id} a[href='/admin/menu_items/#{epuise.id}/edit']"
  end

  test "la carte admin utilise le design system : interrupteur épuisé, pastille allergènes, état vide" do
    sign_in_as
    epuise = @restaurant.menu_items.create!(category: @category, name: "Kebab épuisé", price_cents: 850, available: false)
    sans_allergene = @restaurant.menu_items.create!(category: @category, name: "Frites", price_cents: 350,
      allergens: [], available: true)

    get "/admin/menu"

    assert_response :success
    assert_select "li#menu_item_#{@item.id} .bip-switch input[type='checkbox']"
    assert_select "li#menu_item_#{epuise.id} .bip-switch input[type='checkbox'][checked]"
    assert_select "li#menu_item_#{epuise.id} .bip-out-badge", "Épuisé"
    assert_select "li#menu_item_#{@item.id} .bip-out-badge", count: 0
    assert_select "li#menu_item_#{sans_allergene.id} .bip-tag--allergen", "Allergènes à vérifier"
    assert_select ".bip-banner--warn", text: /allergènes/
    # Repli sans JS : le bouton de soumission est visible (pas sr-only) ; Stimulus le masque au connect().
    assert_select "li#menu_item_#{@item.id} form[action='/admin/menu_items/#{@item.id}/toggle_available'] input[type='submit'].bip-btn:not(.bip-sr-only)", value: "Mettre à jour"
    assert_select "li#menu_item_#{@item.id} input[type='submit'][data-menu-editor-target='fallback']"
  end

  test "carte sans catégorie : état vide avec les actions Importer et Ajouter" do
    @restaurant.menu_items.destroy_all
    @restaurant.categories.destroy_all
    sign_in_as

    get "/admin/menu"

    assert_response :success
    assert_select ".bip-empty", text: /Votre carte est vide/
    assert_select ".bip-empty a", text: /Importer/
    assert_select ".bip-empty a", text: /Ajouter un plat/
  end

  test "le nombre de requêtes SQL de la carte est borné (pas de N+1)" do
    @item.photo.attach(io: File.open(file_fixture("plat.jpg")), filename: "plat.jpg", content_type: "image/jpeg")
    sign_in_as

    requetes = lambda do
      nombre = 0
      callback = lambda do |_nom, _debut, _fin, _unique_id, payload|
        nombre += 1 unless payload[:name] == "SCHEMA" || payload[:cached]
      end
      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { get "/admin/menu" }
      nombre
    end

    reference = requetes.call
    assert_response :success

    autre_categorie = @restaurant.categories.create!(name: "Burgers", position: 1)
    3.times do |i|
      categorie = i.zero? ? autre_categorie : @restaurant.categories.create!(name: "Cat #{i}", position: i + 1)
      2.times do |j|
        plat = @restaurant.menu_items.create!(category: categorie, name: "Plat #{i}-#{j}", price_cents: 500)
        plat.photo.attach(io: File.open(file_fixture("plat.jpg")), filename: "plat.jpg", content_type: "image/jpeg")
      end
    end

    assert_equal reference, requetes.call, "charger plus de catégories/plats avec photos ne doit pas multiplier les requêtes"
  end
end
