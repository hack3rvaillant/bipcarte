require "test_helper"

class AdminOnboardingTest < ActionDispatch::IntegrationTest
  test "/admin/onboarding sans session redirige vers /admin/login" do
    get "/admin/onboarding"

    assert_response :redirect
    assert_redirected_to "/admin/login"
  end

  test "le gérant voit son restaurant (nom, slug), le lien carte et les prochaines étapes" do
    sign_in_as

    get "/admin/onboarding"

    assert_response :success
    assert_select "h1", /Kebab du Coin/
    assert_select "dd", "Kebab du Coin"
    assert_select "dd code", "kebab-admin"
    assert_select "a[href='/admin/menu']", text: /Ouvrir ma carte/
    assert_select "form[action='/admin/demo_data'] button[type='submit']",
                  text: "Injecter un jeu de données de démo"
    assert_select "a[href='/admin/tester']", text: "Tester"
    assert_select "button[disabled]", text: "Tester", count: 0
    assert_select "a[href='/admin/onboarding'][aria-current='page']", text: "Onboarding"
  end

  test "un gérant ne voit que son restaurant, jamais celui d'un autre" do
    autre = Restaurant.create!(name: "Autre Restaurant Secret", slug: "autre-secret-128")
    User.create!(email_address: "autre@example.com", password: "password123",
      password_confirmation: "password123", restaurant: autre)

    sign_in_as

    get "/admin/onboarding"

    assert_response :success
    assert_select "dd", "Kebab du Coin"
    assert_select "dd code", "kebab-admin"
    assert_no_match(/Autre Restaurant Secret/, response.body)
    assert_no_match(/autre-secret-128/, response.body)
  end
end
