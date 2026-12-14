require "test_helper"

class AdminDashboardControllerTest < ActionDispatch::IntegrationTest
  test "GET /admin rend le tableau de bord une fois connecté" do
    sign_in_as

    get "/admin"

    assert_response :success
    assert_select "h1", "Admin"
    assert_select "title", /Admin/
  end

  test "les sous-routes admin sont servies par le catch-all une fois connecté" do
    sign_in_as

    %w[/admin/menu /admin/orders /admin/tables /admin/settings].each do |path|
      get path

      assert_response :success, "réponse attendue en 200 pour #{path}"
      assert_select "h1", "Admin"
    end
  end
end
