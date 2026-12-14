require "test_helper"

class AdminSessionsControllerTest < ActionDispatch::IntegrationTest
  test "GET /admin/login affiche le formulaire de connexion" do
    get admin_login_path

    assert_response :success
    assert_select "h1", "Connexion"
    assert_select ".login-wrap .login-card"
    assert_select ".login-card .bip-input", count: 2
    assert_select ".login-card .bip-field-label", count: 2
    assert_select ".login-card input[type='submit'].bip-btn--primary[value='Se connecter']"
    assert_select "button", text: "Afficher le mot de passe"
    assert_select "form[action='#{admin_login_path}']" do
      assert_select "input[name='email_address']"
      assert_select "input[name='password']"
    end
  end

  test "POST /admin/login avec les bons identifiants crée une session et ouvre /admin" do
    assert_difference "Session.count", 1 do
      sign_in_as
    end

    assert_response :redirect
    assert_redirected_to "/admin"

    get "/admin"
    assert_response :success
    assert_select "h1", "Admin"
  end

  test "la session est portée par un cookie signé HttpOnly SameSite=Lax" do
    sign_in_as

    cookies = Array(response.headers["Set-Cookie"]).join("\n")
    assert_match(/session_id=/, cookies)
    assert_match(/httponly/i, cookies)
    assert_match(/samesite=lax/i, cookies)
  end

  test "mauvais mot de passe : 422, aucune session, message générique" do
    assert_no_difference "Session.count" do
      post admin_login_path, params: { email_address: users(:admin).email_address, password: "mauvais-password" }
    end

    assert_response :unprocessable_entity
    assert_select "h1", "Connexion"
    assert_select "form[action='#{admin_login_path}']"
    assert_select ".bip-banner--error[role='alert']", text: /Email ou mot de passe incorrect/, count: 1
    assert_select "[role='alert']", count: 1
    assert_equal 1, response.body.scan("Email ou mot de passe incorrect").size
    assert_match "Email ou mot de passe incorrect", response.body

    get "/admin"
    assert_redirected_to "/admin/login"
  end

  test "email inconnu : même 422 et même message générique (pas d'énumération)" do
    assert_no_difference "Session.count" do
      post admin_login_path, params: { email_address: "inconnu@bipcarte.fr", password: "password123" }
    end

    assert_response :unprocessable_entity
    assert_match "Email ou mot de passe incorrect", response.body
  end

  test "POST sans mot de passe : 422, aucune session, pas d'exception" do
    assert_no_difference "Session.count" do
      post admin_login_path, params: { email_address: users(:admin).email_address }
    end

    assert_response :unprocessable_entity
    assert_select "h1", "Connexion"
    assert_match "Email ou mot de passe incorrect", response.body

    get "/admin"
    assert_redirected_to "/admin/login"
  end

  test "POST sans email : 422, aucune session, pas d'exception" do
    assert_no_difference "Session.count" do
      post admin_login_path, params: { password: "password123" }
    end

    assert_response :unprocessable_entity
    assert_select "h1", "Connexion"
    assert_match "Email ou mot de passe incorrect", response.body

    get "/admin"
    assert_redirected_to "/admin/login"
  end

  test "POST avec email et mot de passe vides : 422, aucune session, pas d'exception" do
    assert_no_difference "Session.count" do
      post admin_login_path, params: { email_address: "", password: "" }
    end

    assert_response :unprocessable_entity
    assert_match "Email ou mot de passe incorrect", response.body
  end

  test "11e tentative de connexion en moins de 3 minutes : 429" do
    10.times do
      post admin_login_path, params: { email_address: "test@bipcarte.fr", password: "mauvais-password" }
      assert_response :unprocessable_entity
    end

    assert_no_difference "Session.count" do
      sign_in_as
    end

    assert_response :too_many_requests

    get "/admin"
    assert_redirected_to "/admin/login"
  end

  test "DELETE /admin/logout efface la session" do
    sign_in_as
    get "/admin"
    assert_response :success

    assert_difference "Session.count", -1 do
      delete admin_logout_path
    end

    assert_response :redirect
    assert_redirected_to "/admin/login"

    get "/admin"
    assert_redirected_to "/admin/login"
  end
end
