require "test_helper"

class AdminDemoDataControllerTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = restaurants(:bipcarte)
    @other_restaurant = Restaurant.create!(name: "Autre Resto", slug: "autre-resto-#{SecureRandom.hex(4)}")
    @other_user = User.create!(
      email_address: "autre-#{SecureRandom.hex(4)}@bipcarte.fr",
      password: "password123", password_confirmation: "password123",
      restaurant: @other_restaurant
    )
  end

  test "POST anonyme ⇒ redirection login, aucune donnée créée" do
    assert_no_difference [ "Category.count", "MenuItem.count", "Table.count" ] do
      post admin_demo_data_path
    end
    assert_redirected_to "/admin/login"
  end

  test "POST par le gérant d'un autre restaurant ciblant bipcarte ⇒ 404 et aucun changement" do
    sign_in_as(@other_user)

    assert_no_difference [ "Category.count", "MenuItem.count", "Table.count" ] do
      post admin_demo_data_path, params: { restaurant_id: @restaurant.id }
    end
    assert_response :not_found
    assert_equal 0, @restaurant.categories.count
    assert_equal 0, @other_restaurant.categories.count
  end

  test "POST par le gérant d'un autre restaurant avec slug étranger ⇒ 404" do
    sign_in_as(@other_user)

    assert_no_difference [ "Category.count", "MenuItem.count", "Table.count" ] do
      post admin_demo_data_path, params: { restaurant_slug: @restaurant.slug }
    end
    assert_response :not_found
  end

  test "POST valide du gérant ⇒ données créées pour son restaurant, redirection + notice" do
    sign_in_as

    assert_difference -> { @restaurant.categories.count } => 4 do
      assert_difference -> { @restaurant.menu_items.count } => 10 do
        assert_difference -> { @restaurant.tables.count } => 4 do
          post admin_demo_data_path
        end
      end
    end

    assert_redirected_to admin_onboarding_path
    follow_redirect!
    assert_response :success
    assert_select ".admin-flash", text: /Jeu de données de démo injecté/
    assert_select "[data-demo-data-summary='created']"
    assert_select "[data-demo-data-summary='created']", text: /4 catégories.*10 plats.*4 tables/
    assert_equal 0, @other_restaurant.categories.count
  end

  test "un gérant ne seede que son propre restaurant" do
    sign_in_as(@other_user)
    post admin_demo_data_path
    assert_redirected_to admin_onboarding_path

    assert_equal 0, @restaurant.categories.count
    assert_equal 4, @other_restaurant.categories.count
    assert_equal 10, @other_restaurant.menu_items.count
    assert_equal 4, @other_restaurant.tables.count
  end

  test "deuxième clic ⇒ message clair « déjà présent » sans doublon" do
    sign_in_as
    post admin_demo_data_path
    follow_redirect!

    assert_no_difference [ "Category.count", "MenuItem.count", "Table.count" ] do
      post admin_demo_data_path
    end
    assert_redirected_to admin_onboarding_path
    follow_redirect!
    assert_select ".admin-flash", text: /déjà présent/
    assert_select "[data-demo-data-summary='already_present']"
    assert_select "[data-demo-data-summary='already_present']", text: /Aucune donnée n'a été ajoutée/
  end

  test "CSRF actif : POST sans jeton est refusé et ne crée rien" do
    previous = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
    sign_in_as

    assert_no_difference [ "Category.count", "MenuItem.count", "Table.count" ] do
      post admin_demo_data_path
    end
    assert_response :unprocessable_entity
  ensure
    ActionController::Base.allow_forgery_protection = previous
  end

  test "échec de validation simulé ⇒ transaction annulée, aucune donnée partielle, redirect alerte" do
    sign_in_as
    invalid_menu = {
      "Boissons" => [ [ "Boisson invalide", "Prix manquant", nil, 0, [], [], "bar", {} ] ]
    }

    original = DemoMenuData.method(:demo_menu)
    DemoMenuData.define_singleton_method(:demo_menu) { invalid_menu }
    begin
      assert_no_difference [ "Category.count", "MenuItem.count", "Table.count" ] do
        post admin_demo_data_path
      end
    ensure
      DemoMenuData.define_singleton_method(:demo_menu, original)
    end

    assert_redirected_to admin_onboarding_path
    follow_redirect!
    assert_select ".admin-flash", text: /Injection impossible/
    assert_select "[data-demo-data-summary]", count: 0
  end

  test "la carte de chaque table créée est accessible via /r/<slug>/t/<token>" do
    sign_in_as
    post admin_demo_data_path

    @restaurant.tables.each do |table|
      assert_equal "/r/#{@restaurant.slug}/t/#{table.token}", table.scan_path
    end

    get @restaurant.tables.first.scan_path
    assert_response :success
  end

  test "le tableau de bord expose le bouton de démo" do
    sign_in_as
    get admin_root_path

    assert_response :success
    assert_select "form[action='#{admin_demo_data_path}'] button", text: "Injecter un jeu de données de démo"
  end
end
