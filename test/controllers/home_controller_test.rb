require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  test "GET / affiche la landing Bipcarte" do
    get "/"

    assert_response :success
    assert_equal "text/html", response.media_type
    assert_select "h1", "Bipcarte"
    assert_select "title", /Bipcarte/
    assert_includes response.body, "Commandez, on vous appelle."
  end
end
