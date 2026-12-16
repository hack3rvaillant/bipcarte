require "test_helper"

class AdminDashboardControllerTest < ActionDispatch::IntegrationTest
  test "GET /admin rend le tableau de bord une fois connecté" do
    sign_in_as

    get "/admin"

    assert_response :success
    assert_select "h1", "Admin"
    assert_select "title", /Admin/
  end

  test "le tableau de bord propose les quatre raccourcis et signale une carte et des tables vides" do
    sign_in_as

    get "/admin"

    assert_select "main#contenu a[href='/admin/menu']", text: /Carte/
    assert_select "main#contenu a[href='/admin/tables']", text: /Tables/
    assert_select "main#contenu a[href='/admin/menu/imports/new']", text: /Importer ma carte/
    assert_select "main#contenu a[href='/admin/tables']", text: /Voir la carte client/
    assert_select "[role='status']", text: /Aucune table active/
    assert_select "[role='status']", text: /Votre carte est vide/
    assert_select "a.admin-shortcut[href='/admin/tables']", text: /0 table active/
  end

  test "les raccourcis affichent les compteurs et ouvrent la carte client quand une table est active" do
    restaurant = restaurants(:bipcarte)
    category = restaurant.categories.create!(name: "Burgers", position: 0)
    restaurant.menu_items.create!(category: category, name: "Burger", price_cents: 900)
    restaurant.tables.create!(label: "Table 6", token: "table-com58-inactive", active: false)
    restaurant.tables.create!(label: "Table 7", token: "table-com58", active: true)
    sign_in_as

    get "/admin"

    assert_select "main#contenu a[href='/admin/menu']", text: /1 catégorie · 1 plat/
    assert_select "main#contenu a[href='/admin/tables']", text: /1 table active/
    assert_select "a.admin-shortcut[href='/r/kebab-admin/t/table-com58'][target='_blank'][rel='noopener']", text: /Table 7/
    assert_select "a.admin-shortcut[href='/r/kebab-admin/t/table-com58-inactive']", count: 0
    assert_select "[role='status']", count: 0
  end

  test "une table inactive n'ouvre pas l'aperçu client et affiche l'état vide" do
    restaurant = restaurants(:bipcarte)
    restaurant.tables.create!(label: "Table 9", token: "table-com58-off", active: false)
    sign_in_as

    get "/admin"

    assert_select "[role='status']", text: /Aucune table active/
    assert_select "a.admin-shortcut--unavailable[href='/admin/tables']", text: /Aucune table active/
    assert_select "a.admin-shortcut[href^='/r/'][target='_blank']", count: 0
  end

  test "le compteur de tables actives s'accorde au pluriel" do
    restaurant = restaurants(:bipcarte)
    restaurant.tables.create!(label: "Table 1", token: "table-com58-1", active: true)
    restaurant.tables.create!(label: "Table 2", token: "table-com58-2", active: true)
    sign_in_as

    get "/admin"

    assert_select "a.admin-shortcut[href='/admin/tables']", text: /2 tables actives/
  end

  test "les compteurs de catégories et de plats s'accordent au pluriel en français" do
    restaurant = restaurants(:bipcarte)
    burgers = restaurant.categories.create!(name: "Burgers", position: 0)
    restaurant.categories.create!(name: "Desserts", position: 1)
    restaurant.menu_items.create!(category: burgers, name: "Burger", price_cents: 900)
    restaurant.menu_items.create!(category: burgers, name: "Frites", price_cents: 300)
    sign_in_as

    get "/admin"

    assert_select "main#contenu a[href='/admin/menu']", text: /2 catégories · 2 plats/
    assert_no_match(/\b[2-9]\d* (?:catégorie|plat)\b(?!s)/, response.body)
  end

  test "les compteurs et l'aperçu ne comptent que le restaurant connecté" do
    restaurant = restaurants(:bipcarte)
    category = restaurant.categories.create!(name: "Burgers")
    restaurant.menu_items.create!(category: category, name: "Burger", price_cents: 900)
    restaurant.tables.create!(label: "Table 1", token: "table-com58-a", active: true)

    autre = Restaurant.create!(name: "Autre", slug: "autre-resto-com58")
    autre_categorie = autre.categories.create!(name: "Pizzas")
    autre.menu_items.create!(category: autre_categorie, name: "Pizza", price_cents: 1100)
    autre.menu_items.create!(category: autre_categorie, name: "Calzone", price_cents: 1200)
    autre.tables.create!(label: "Table A", token: "table-com58-autre", active: true)
    sign_in_as

    get "/admin"

    assert_select "main#contenu a[href='/admin/menu']", text: /1 catégorie · 1 plat/
    assert_select "main#contenu a[href='/admin/tables']", text: /1 table active/
    assert_select "a.admin-shortcut[href='/r/kebab-admin/t/table-com58-a'][target='_blank']"
    assert_select "a.admin-shortcut[href='/r/autre-resto-com58/t/table-com58-autre']", count: 0
  end

  test "la navigation admin marque la page courante et garde la déconnexion distincte" do
    restaurant = restaurants(:bipcarte)
    restaurant.categories.create!(name: "Burgers")
    sign_in_as

    {
      "/admin" => [ "Tableau de bord", "/admin" ],
      "/admin/menu" => [ "Carte", "/admin/menu" ],
      "/admin/categories/new" => [ "Carte", "/admin/menu" ],
      "/admin/menu/imports/new" => [ "Carte", "/admin/menu" ],
      "/admin/tables" => [ "Tables", "/admin/tables" ],
      "/admin/tables/print" => [ "Tables", "/admin/tables" ],
      "/admin/tables/new" => [ "Tables", "/admin/tables" ],
      "/admin/tester" => [ "Tester", "/admin/tester" ]
    }.each do |path, (label, href)|
      get path

      assert_response :success, "réponse attendue en 200 pour #{path}"
      assert_select "header nav a[href='#{href}'][aria-current='page']", text: label
      assert_select "header nav a[aria-current='page']", count: 1
      assert_select "header nav form[action='/admin/logout'] button", text: "Déconnexion"
      assert_select "header a.admin-brand img[alt='Bipcarte']"
    end
  end

  test "toutes les vues admin partagent un seul landmark main et un lien d'évitement" do
    restaurant = restaurants(:bipcarte)
    category = restaurant.categories.create!(name: "Burgers")
    item = restaurant.menu_items.create!(category: category, name: "Burger", price_cents: 900)
    group = item.option_groups.create!(name: "Sauce", min_sel: 1, max_sel: 2)
    option = group.options.create!(name: "Blanche", price_delta_cents: 0)
    table = restaurant.tables.create!(label: "Table 1", token: "table-com58-main", active: true)
    import = restaurant.menu_imports.create!(
      status: "draft",
      draft: { "categories" => [
        { "name" => "Kebabs", "items" => [
          { "name" => "Kebab classique", "description" => "Viande", "price_cents" => 850,
            "station" => "cuisine", "options" => [] }
        ] }
      ] }
    )
    groups_path = "/admin/menu/menu_items/#{item.id}/option_groups"

    [
      "/admin",
      "/admin/menu",
      "/admin/menu/imports/new",
      "/admin/menu/imports/#{import.id}",
      "/admin/categories/new",
      "/admin/categories/#{category.id}/edit",
      "/admin/menu_items/new",
      "/admin/menu_items/#{item.id}/edit",
      groups_path,
      "#{groups_path}/new",
      "#{groups_path}/#{group.id}/edit",
      "#{groups_path}/#{group.id}/options/new",
      "#{groups_path}/#{group.id}/options/#{option.id}/edit",
      "/admin/tables",
      "/admin/tables/new",
      "/admin/tables/#{table.id}/edit",
      "/admin/tables/print",
      "/admin/tester"
    ].each do |path|
      sign_in_as

      get path

      assert_response :success, "réponse attendue en 200 pour #{path}"
      assert_select "main#contenu", count: 1
      assert_select "main main", count: 0
      assert_select "a.admin-skip-link[href='#contenu']", text: "Aller au contenu"
    end
  end

  test "la page de connexion et la 404 admin partagent le même landmark main" do
    get "/admin/login"

    assert_response :success
    assert_select "main#contenu", count: 1
    assert_select "main main", count: 0
    assert_select "a.admin-skip-link[href='#contenu']", text: "Aller au contenu"

    sign_in_as
    get "/admin/menu_items/999999/edit"

    assert_response :not_found
    assert_select "main#contenu", count: 1
    assert_select "main main", count: 0
    assert_select "a.admin-skip-link[href='#contenu']", text: "Aller au contenu"
  end

  test "le flash d'erreur de connexion reste visible et accessible avec son role" do
    post "/admin/login", params: { email_address: "inconnu@example.com", password: "mauvais" }

    assert_response :unprocessable_entity
    assert_select "[role='alert']"
  end

  # /admin/tables est servi par Admin::TablesController (COM-12), protégé par session.
  test "les sous-routes admin sont servies par le catch-all une fois connecté" do
    sign_in_as

    %w[/admin/orders /admin/settings].each do |path|
      get path

      assert_response :success, "réponse attendue en 200 pour #{path}"
      assert_select "h1", "Admin"
    end
  end
end
