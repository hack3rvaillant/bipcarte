require "test_helper"

class AdminTesterControllerTest < ActionDispatch::IntegrationTest
  setup do
    @restaurant = restaurants(:bipcarte)
  end

  test "GET /admin/tester sans session redirige vers la connexion gérant" do
    get "/admin/tester"

    assert_response :redirect
    assert_redirected_to "/admin/login"
  end

  test "le gérant voit les QR de ses tables, les liens carte client et l'accès cuisine" do
    table1 = @restaurant.tables.create!(label: "Table 1", token: "tester-token-1", active: true)
    table2 = @restaurant.tables.create!(label: "Table 2", token: "tester-token-2", active: true)
    inactive = @restaurant.tables.create!(label: "Table 9", token: "tester-token-9", active: false)

    sign_in_as
    get "/admin/tester"

    assert_response :success
    assert_select "h1", "Tester"
    assert_select "title", /Tester/
    assert_select "article.tester-table-card", count: 2
    assert_select "article.tester-table-card[data-table-id='#{table1.id}']" do
      assert_select "svg", count: 1
      assert_select "a[href='#{table1.scan_path}'][target='_blank']"
    end
    assert_select "article.tester-table-card[data-table-id='#{table2.id}'] svg", count: 1
    assert_select "article.tester-table-card[data-table-id='#{inactive.id}']", count: 0
    assert_select "a[href='/admin/tables/print']"
    assert_select "a[href='/kitchen'][target='_blank']"
    assert_includes response.body, "http://www.example.com/kitchen"
    assert_select "ol.tester-steps li", count: 3
  end

  test "un gérant ne voit jamais les tables ni les liens d'un autre restaurant" do
    @restaurant.tables.create!(label: "Table 1", token: "tester-mine", active: true)
    autre = Restaurant.create!(name: "Autre Restaurant Secret", slug: "autre-secret-tester")
    autre.tables.create!(label: "Table 99", token: "tester-autre", active: true)

    sign_in_as
    get "/admin/tester"

    assert_response :success
    assert_select "article.tester-table-card", count: 1
    assert_no_match(/Table 99/, response.body)
    assert_no_match(/autre-secret-tester/, response.body)
    assert_no_match(/tester-autre/, response.body)
  end

  test "état vide sans table active : CTA vers l'injection de démo" do
    sign_in_as
    get "/admin/tester"

    assert_response :success
    assert_select "article.tester-table-card", count: 0
    assert_select "p", text: /Aucune table active/
    assert_select "form[action='/admin/demo_data'] button[type='submit']",
                  text: "Injecter un jeu de données de démo"
  end

  test "carte vide avec des tables : rappel d'injecter la démo" do
    @restaurant.tables.create!(label: "Table 1", active: true)

    sign_in_as
    get "/admin/tester"

    assert_response :success
    assert_select "article.tester-table-card", count: 1
    assert_select "[role='status']", text: /Votre carte est vide/
    assert_select "form[action='/admin/demo_data'] button[type='submit']",
                  text: "Injecter un jeu de données de démo"
  end

  test "aucune requête par table (pas de N+1)" do
    @restaurant.tables.create!(label: "Table 1")

    sign_in_as
    une_table = count_queries { get "/admin/tester" }

    9.times { |i| @restaurant.tables.create!(label: "Table B#{i}") }
    dix_tables = count_queries { get "/admin/tester" }

    assert_response :success
    assert_equal une_table, dix_tables
  end
end
