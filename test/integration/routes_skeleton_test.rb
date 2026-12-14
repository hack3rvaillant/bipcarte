require "test_helper"

class RoutesSkeletonTest < ActionDispatch::IntegrationTest
  test "healthcheck responds" do
    get "/up"
    assert_response :success
  end

  test "root landing responds" do
    get "/"
    assert_response :success
  end

  test "customer menu route responds" do
    restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte-route")
    restaurant.tables.create!(label: "Table 1", token: "table-route-abc123", active: true)

    get "/r/bipcarte-route/t/table-route-abc123"
    assert_response :success
  end

  test "customer order tracking route responds" do
    restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    table = restaurant.tables.create!(label: "Table 1", token: "table-route-order", active: true)
    order = restaurant.orders.create!(table: table)

    get "/r/bipcarte/o/#{order.id}"
    assert_response :success
  end

  test "kitchen route responds once signed in" do
    sign_in_as
    get "/kitchen"
    assert_response :success
  end

  test "display route responds" do
    get "/display"
    assert_response :success
  end

  test "admin root responds once signed in" do
    sign_in_as
    get "/admin"
    assert_response :success
  end

  test "admin nested route responds once signed in" do
    sign_in_as
    get "/admin/menu"
    assert_response :success
  end

  test "pwa manifest responds" do
    get "/manifest.json"
    assert_response :success
  end
end
