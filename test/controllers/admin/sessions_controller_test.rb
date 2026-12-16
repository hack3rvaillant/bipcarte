require "test_helper"

class AdminSessionsControllerTest < ActionDispatch::IntegrationTest
  test "GET /admin/login affiche le formulaire de connexion" do
    get admin_login_path

    assert_response :success
    assert_select "h1", "Connexion"
    assert_select "form[action='#{admin_login_path}']" do
      assert_select "input[name='email_address']"
      assert_select "input[name='password']"
    end
  end

  test "GET /admin/login rend la carte de connexion et le bouton d'affichage du mot de passe" do
    get admin_login_path

    assert_response :success
    assert_select "main.admin-login section.login-card"
    assert_select "section.login-card img[alt='Bipcarte']"
    assert_select "input#email-address[type='email'][autofocus][autocomplete='username'].min-h-11"
    assert_select "input#password[type='password'][autocomplete='current-password'].min-h-11"
    assert_select "button[type='button'][aria-pressed='false'][aria-controls='password']"
    assert_select "form[data-controller='submit-state'][data-submit-state-label-value='Connexion…'] button[type='submit']", text: "Se connecter"
  end

  test "mauvais identifiants : l'alerte porte un id relié aux champs par aria-describedby" do
    post admin_login_path, params: { email_address: users(:admin).email_address, password: "mauvais-password" }

    assert_response :unprocessable_entity
    assert_select "div#login-error[role='alert']", text: /Email ou mot de passe incorrect/
    assert_select "input#email-address[aria-describedby~='login-error']"
    assert_select "input#password[aria-describedby~='login-error']"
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
    # Emails distincts : on isole le compteur IP (le compteur compte 5 échecs /
    # 15 min par email est testé dans test/requests/admin_login_rate_limit_test.rb).
    10.times do |i|
      post admin_login_path, params: { email_address: "test#{i}@bipcarte.fr", password: "mauvais-password" }
      assert_response :unprocessable_entity
    end

    assert_no_difference "Session.count" do
      sign_in_as
    end

    assert_response :too_many_requests

    assert_select "main.admin-login section.login-card"
    assert_select "div[role='alert'].bg-danger-soft",
      text: /Trop de tentatives de connexion\. Réessayez dans quelques minutes\./
    assert_select "a[href='#{admin_login_path}']", text: "Réessayer la connexion"
    assert_no_match "3 minutes", response.body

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
