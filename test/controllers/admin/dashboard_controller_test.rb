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
  end

  test "les raccourcis affichent les compteurs et ouvrent la carte client quand une table est active" do
    restaurant = restaurants(:bipcarte)
    category = restaurant.categories.create!(name: "Burgers", position: 0)
    restaurant.menu_items.create!(category: category, name: "Burger", price_cents: 900)
    restaurant.tables.create!(label: "Table 7", token: "table-com58", active: true)
    sign_in_as

    get "/admin"

    assert_select "main#contenu a[href='/admin/menu']", text: /1 catégorie · 1 plat/
    assert_select "main#contenu a[href='/admin/tables']", text: /1 table/
    assert_select "a.admin-shortcut[href='/r/kebab-admin/t/table-com58'][target='_blank'][rel='noopener']", text: /Table 7/
    assert_select "[role='status']", count: 0
  end

  test "la navigation admin marque la page courante et garde la déconnexion distincte" do
    sign_in_as

    {
      "/admin" => [ "Tableau de bord", "/admin" ],
      "/admin/menu" => [ "Carte", "/admin/menu" ],
      "/admin/tables" => [ "Tables", "/admin/tables" ]
    }.each do |path, (label, href)|
      get path

      assert_response :success
      assert_select "header nav a[href='#{href}'][aria-current='page']", text: label
      assert_select "header nav a[aria-current='page']", count: 1
      assert_select "header nav form[action='/admin/logout'] button", text: "Déconnexion"
      assert_select "header a.admin-brand img[alt='Bipcarte']"
    end
  end

  test "toutes les vues admin partagent un seul landmark main et un lien d'évitement" do
    sign_in_as

    %w[/admin /admin/menu /admin/tables /admin/menu/imports/new].each do |path|
      get path

      assert_response :success
      assert_select "main#contenu", count: 1
      assert_select "main main", count: 0
      assert_select "a.admin-skip-link[href='#contenu']", text: "Aller au contenu"
    end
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
