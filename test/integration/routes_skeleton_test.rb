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
    get "/r/bipcarte/t/table-12-abc123"
    assert_response :success
  end

  test "customer order tracking route responds" do
    get "/r/bipcarte/o/42"
    assert_response :success
  end

  test "kitchen route responds" do
    get "/kitchen"
    assert_response :success
  end

  test "display route responds" do
    get "/display"
    assert_response :success
  end

  test "admin root responds" do
    get "/admin"
    assert_response :success
  end

  test "admin nested route responds" do
    get "/admin/menu"
    assert_response :success
  end

  test "pwa manifest responds" do
    get "/manifest.json"
    assert_response :success
  end
end
