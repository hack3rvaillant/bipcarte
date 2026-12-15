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
    assert_select "li#menu_item_#{epuise.id} .sold-out", text: "Épuisé"
    assert_select "li#menu_item_#{epuise.id} form[action='/admin/menu_items/#{epuise.id}/toggle_available?available=true']"
    assert_select "li#menu_item_#{epuise.id} [aria-label=?]", "Remettre en vente : Kebab épuisé"
    assert_select "li#menu_item_#{epuise.id} a[href='/admin/menu_items/#{epuise.id}/edit']"

    # Plat disponible : la bascule cible explicitement l'état « épuisé » (idempotent).
    assert_select "li#menu_item_#{@item.id} form[action='/admin/menu_items/#{@item.id}/toggle_available?available=false']"
    assert_select "li#menu_item_#{@item.id} [aria-label=?]", "Marquer épuisé : Kebab classique"
    assert_select "li#menu_item_#{@item.id} .sold-out", count: 0
  end

  test "la carte admin affiche des libellés français, un prix à deux décimales et un poste lisible" do
    sign_in_as
    @item.update!(price_cents: 1090, station: "bar", kcal: 620,
                  labels: %w[vegetarien sans_gluten], allergens: %w[fruits_a_coque lait])

    get "/admin/menu"

    assert_response :success
    ligne = css_select("li#menu_item_#{@item.id}").text
    assert_includes ligne, "10,90 €"
    assert_includes ligne, "620 kcal"
    assert_includes ligne, "Poste : Bar"
    assert_includes ligne, "Végétarien"
    assert_includes ligne, "Sans gluten"
    assert_includes ligne, "Allergènes : Fruits à coque, Lait"
    %w[vegetarien sans_gluten fruits_a_coque].each do |code_technique|
      assert_not_includes ligne, code_technique, "aucun code technique visible"
    end
  end

  test "la carte admin signale les plats sans allergènes renseignés" do
    sign_in_as
    get "/admin/menu"

    assert_response :success
    assert_select "li#menu_item_#{@item.id}", text: /Allergènes à vérifier/
  end

  test "les suppressions sont confirmées avec le nom du plat ou de la catégorie et les compteurs par catégorie sont affichés" do
    sign_in_as
    get "/admin/menu"

    assert_response :success
    assert_select "section#category_#{@category.id} header", text: /1 plat(?!s)/
    assert_select "form[action='/admin/categories/#{@category.id}'] button", text: "Supprimer la catégorie"
    assert_select "form[action='/admin/categories/#{@category.id}'][data-turbo-confirm=?]",
                  "Supprimer la catégorie « #{@category.name} » et tous ses plats ? Cette action est définitive."
    assert_select "form[action='/admin/menu_items/#{@item.id}'][data-turbo-confirm=?]",
                  "Supprimer « #{@item.name} » ? Cette action est définitive."
  end

  test "les confirmations de suppression échappent les noms contenant guillemets et chevrons" do
    sign_in_as
    @category.update!(name: 'Menus "Spéciaux" <b>')
    @item.update!(name: 'Kebab "Maison" <i>')

    get "/admin/menu"

    assert_response :success
    assert_select "form[action='/admin/categories/#{@category.id}'][data-turbo-confirm=?]",
                  'Supprimer la catégorie « Menus "Spéciaux" <b> » et tous ses plats ? Cette action est définitive.'
    assert_select "form[action='/admin/menu_items/#{@item.id}'][data-turbo-confirm=?]",
                  'Supprimer « Kebab "Maison" <i> » ? Cette action est définitive.'
    assert_select "form[action='/admin/categories/#{@category.id}'][data-turbo-confirm*='<script']", count: 0
  end

  test "les compteurs français s'accordent : 0 plat, 1 plat, 2 plats et 3 plats" do
    sign_in_as
    vide = @restaurant.categories.create!(name: "Desserts", position: 1)

    get "/admin/menu"
    assert_response :success
    assert_select "section#category_#{@category.id} header", text: /1 plat(?!s)/
    assert_select "section#category_#{vide.id} header", text: /0 plat(?!s)/
    assert_select "header.mb-5 p", text: /1 plat(?!s)/

    @restaurant.menu_items.create!(category: @category, name: "Plat 2", price_cents: 500, position: 1)
    @restaurant.menu_items.create!(category: @category, name: "Plat 3", price_cents: 500, position: 2)

    get "/admin/menu"
    assert_response :success
    assert_select "section#category_#{@category.id} header", text: /3 plats/
    assert_select "header.mb-5 p", text: /3 plats/
    assert_select "section#category_#{vide.id} header", text: /0 plat(?!s)/
    assert_no_match(/\b[2-9]\d* plat\b(?!s)/, response.body)

    @restaurant.menu_items.create!(category: @category, name: "Plat 4", price_cents: 500, position: 3)
    get "/admin/menu"
    assert_select "section#category_#{@category.id} header", text: /4 plats/
  end

  test "la carte vide invite à créer sa première catégorie" do
    @item.destroy!
    @category.destroy!
    sign_in_as

    get "/admin/menu"

    assert_response :success
    assert_select "a[href='#{new_admin_category_path}']", text: "Créer ma première catégorie"
    assert_select "a[href='#{new_admin_menu_import_path}']", minimum: 1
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
