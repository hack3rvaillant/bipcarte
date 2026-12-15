require "test_helper"

class AdminAuthenticationTest < ActionDispatch::IntegrationTest
  test "/admin sans session redirige vers /admin/login" do
    get "/admin"

    assert_response :redirect
    assert_redirected_to "/admin/login"
  end

  test "les sous-routes admin sans session redirigent vers /admin/login" do
    %w[/admin/menu /admin/tables /admin/orders /admin/settings].each do |path|
      get path

      assert_response :redirect, "redirection attendue pour #{path}"
      assert_redirected_to "/admin/login"
    end
  end

  test "/kitchen sans session redirige vers /admin/login" do
    get "/kitchen"

    assert_response :redirect
    assert_redirected_to "/admin/login"
  end

  test "les routes publiques restent accessibles sans session" do
    restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    restaurant.tables.create!(label: "Table 12", token: "table-12-abc123", active: true)

    get "/up"
    assert_response :success

    get "/"
    assert_response :success

    get "/r/bipcarte/t/table-12-abc123"
    assert_response :success

    get "/manifest.json"
    assert_response :success

    get "/service-worker"
    assert_response :success

    get "/display"
    assert_response :success
  end

  test "/admin/login reste accessible sans session" do
    get "/admin/login"

    assert_response :success
  end

  test "/admin avec session affiche le tableau de bord et la navigation admin" do
    sign_in_as

    get "/admin"

    assert_response :success
    assert_select "h1", "Admin"
    assert_select "header nav a[href='/admin/menu']", "Carte"
    assert_select "header nav a[href='/admin/tables']", "Tables"
    assert_select "header nav form[action='/admin/logout']"
  end

  test "un compte sans restaurant rattaché reçoit 404 sur l'admin (pas de fuite de données)" do
    orphelin = User.create!(email_address: "orphelin@example.com", password: "password123", password_confirmation: "password123")
    sign_in_as(orphelin)

    get "/admin"

    assert_response :not_found
    assert_select "main#contenu .admin-error-page", text: /Cette page n'existe pas/
    assert_select "main#contenu .admin-error-page a[href='/admin']", text: "Retour au tableau de bord"
  end

  test "le mot de passe est filtré des logs" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)

    assert_equal "[FILTERED]", filter.filter("password" => "secret-tres-prive")["password"]
    assert_equal "[FILTERED]", filter.filter("password_confirmation" => "secret-tres-prive")["password_confirmation"]
  end
end
