require "test_helper"

class RegistrationFlowTest < ActionDispatch::IntegrationTest
  def valid_params(overrides = {})
    {
      registration: {
        restaurant_name: "Kebab du Coin",
        email_address: "gerant@example.com",
        password: "password123",
        password_confirmation: "password123"
      }.merge(overrides)
    }
  end

  test "GET /inscription accessible anonymement avec le formulaire en un écran" do
    get "/inscription"

    assert_response :success
    assert_select "form[action='/inscription'][method='post']"
    assert_select "input[name='registration[restaurant_name]'][required]"
    assert_select "input[name='registration[email_address]'][type='email'][required]"
    assert_select "input[name='registration[password]'][type='password'][required]"
    assert_select "input[name='registration[password_confirmation]'][type='password'][required]"
    assert_select "input[name*='slug']", count: 0
    assert_select "input[type='submit'][value='Créer mon restaurant']"
  end

  test "POST valide crée restaurant + gérant, ouvre une session et redirige vers l'onboarding" do
    assert_difference -> { Restaurant.count } => 1, -> { User.count } => 1, -> { Session.count } => 1 do
      post "/inscription", params: valid_params(
        restaurant_name: "Kebab du Coin",
        email_address: "  Nouveau@BipCarte.FR "
      )
    end

    assert_response :see_other
    assert_redirected_to "/admin/onboarding"

    restaurant = Restaurant.order(:id).last
    assert_equal "kebab-du-coin", restaurant.slug
    assert restaurant.trial?
    assert_not restaurant.trial_expired?

    user = User.order(:id).last
    assert_equal "nouveau@bipcarte.fr", user.email_address
    assert_equal restaurant.id, user.restaurant_id

    follow_redirect!
    assert_response :success
    assert_select "h1", /Bienvenue, Kebab du Coin/
  end

  test "POST avec email déjà utilisé : erreur de validation, aucun restaurant créé, compte intact" do
    existing = users(:admin)

    assert_no_difference [ "Restaurant.count", "User.count", "Session.count" ] do
      post "/inscription", params: valid_params(email_address: existing.email_address)
    end

    assert_response :unprocessable_entity
    assert_select ".bip-form-errors[role='alert']"
    assert_select ".bip-form-errors li", text: /Email/
    assert_equal existing.email_address, existing.reload.email_address
  end

  test "POST avec mot de passe court : erreurs et rollback" do
    assert_no_difference [ "Restaurant.count", "User.count", "Session.count" ] do
      post "/inscription", params: valid_params(password: "court", password_confirmation: "court")
    end

    assert_response :unprocessable_entity
    assert_select ".bip-form-errors[role='alert']"
  end

  test "POST avec confirmation différente : erreurs et rollback" do
    assert_no_difference [ "Restaurant.count", "User.count", "Session.count" ] do
      post "/inscription", params: valid_params(password_confirmation: "autre-password")
    end

    assert_response :unprocessable_entity
    assert_select "#registration_password_confirmation-error"
  end

  test "POST sans password_confirmation : 422, aucun restaurant, utilisateur ni session créés" do
    params = valid_params
    params[:registration].delete(:password_confirmation)

    assert_no_difference [ "Restaurant.count", "User.count", "Session.count" ] do
      post "/inscription", params: params
    end

    assert_response :unprocessable_entity
    assert_select "#registration_password_confirmation-error",
      text: /Confirmez votre mot de passe/
  end

  test "POST avec nom vide : erreurs et rollback" do
    assert_no_difference [ "Restaurant.count", "User.count", "Session.count" ] do
      post "/inscription", params: valid_params(restaurant_name: "")
    end

    assert_response :unprocessable_entity
    assert_select ".bip-form-errors[role='alert']"
    assert_select "#registration_restaurant_name-error"
  end

  test "un gérant déjà connecté est redirigé vers /admin" do
    sign_in_as

    get "/inscription"
    assert_response :redirect
    assert_redirected_to "/admin"

    assert_no_difference [ "Restaurant.count", "User.count", "Session.count" ] do
      post "/inscription", params: valid_params
    end
    assert_response :redirect
    assert_redirected_to "/admin"
  end
end
