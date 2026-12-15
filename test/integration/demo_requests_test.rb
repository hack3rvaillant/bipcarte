require "test_helper"

class DemoRequestsTest < ActionDispatch::IntegrationTest
  SUCCESS_MESSAGE = "Merci ! Votre demande est bien enregistrée. " \
    "Nous vous recontactons sous 1 jour ouvré au numéro ou à l'adresse indiqués. À très vite !"

  def valid_params(overrides = {})
    {
      restaurant_name: "Kebab du Coin",
      city: "Saint-Médard-en-Jalles",
      contact: "06 12 34 56 78",
      message: "15 tables, une imprimante 80 mm.",
      consent: "1"
    }.merge(overrides)
  end

  test "POST valide enregistre la demande et redirige en 303 vers #demo" do
    with_env("DEMO_NOTIFICATION_EMAIL" => nil) do
      assert_difference -> { DemoRequest.count }, 1 do
        post demo_requests_path, params: { demo_request: valid_params }
      end

      assert_response :see_other
      assert_redirected_to "/#demo"
      assert_equal SUCCESS_MESSAGE, flash[:notice]

      follow_redirect!
      assert_response :success
      assert_includes response.body, "Merci ! Votre demande est bien enregistrée."
      # En succès, le formulaire n'est plus affiché.
      assert_select "form.demo-form", 0
    end
  end

  test "POST valide programme un e-mail quand DEMO_NOTIFICATION_EMAIL est défini" do
    with_env("DEMO_NOTIFICATION_EMAIL" => "demo@bipcarte.fr") do
      assert_enqueued_emails 1 do
        post demo_requests_path, params: { demo_request: valid_params }
      end
      assert_response :see_other

      perform_enqueued_jobs
      enqueued = ActionMailer::Base.deliveries.last
      assert_equal [ "demo@bipcarte.fr" ], enqueued.to
      assert_equal "Nouvelle demande de démo — Kebab du Coin", enqueued.subject
    end
  end

  test "en staging, l'e-mail part vers demo@bipcarte.fr avec le sujet préfixé [STAGING] " do
    with_env("STAGING_PROTECTED" => "true", "DEMO_NOTIFICATION_EMAIL" => "autre@example.com") do
      assert_enqueued_emails 1 do
        post demo_requests_path, params: { demo_request: valid_params }
      end
      assert_response :see_other

      perform_enqueued_jobs
      enqueued = ActionMailer::Base.deliveries.last
      assert_equal [ "demo@bipcarte.fr" ], enqueued.to
      assert_equal "[STAGING] Nouvelle demande de démo — Kebab du Coin", enqueued.subject
    end
  end

  test "en staging, même sans DEMO_NOTIFICATION_EMAIL la notification part vers demo@bipcarte.fr" do
    with_env("STAGING_PROTECTED" => "true", "DEMO_NOTIFICATION_EMAIL" => nil) do
      assert_enqueued_emails 1 do
        post demo_requests_path, params: { demo_request: valid_params }
      end
      assert_response :see_other

      perform_enqueued_jobs
      enqueued = ActionMailer::Base.deliveries.last
      assert_equal [ "demo@bipcarte.fr" ], enqueued.to
      assert_equal "[STAGING] Nouvelle demande de démo — Kebab du Coin", enqueued.subject
    end
  end

  test "hors staging (STAGING_PROTECTED=false), destinataire et sujet restent inchangés" do
    with_env("STAGING_PROTECTED" => "false", "DEMO_NOTIFICATION_EMAIL" => "equipe@example.com") do
      assert_enqueued_emails 1 do
        post demo_requests_path, params: { demo_request: valid_params }
      end
      assert_response :see_other

      perform_enqueued_jobs
      enqueued = ActionMailer::Base.deliveries.last
      assert_equal [ "equipe@example.com" ], enqueued.to
      assert_equal "Nouvelle demande de démo — Kebab du Coin", enqueued.subject
    end
  end

  test "sans DEMO_NOTIFICATION_EMAIL la demande est créée sans e-mail" do
    with_env("DEMO_NOTIFICATION_EMAIL" => nil) do
      assert_no_enqueued_emails do
        assert_difference -> { DemoRequest.count }, 1 do
          post demo_requests_path, params: { demo_request: valid_params }
        end
      end
      assert_response :see_other
    end
  end

  test "un échec de programmation de l'e-mail n'empêche pas l'enregistrement de la demande" do
    failing_delivery = Object.new
    failing_delivery.define_singleton_method(:deliver_later) { raise "SMTP indisponible" }
    original_notify = DemoRequestMailer.method(:notify)
    DemoRequestMailer.define_singleton_method(:notify) { |*, **| failing_delivery }

    begin
      with_env("DEMO_NOTIFICATION_EMAIL" => "demo@bipcarte.fr") do
        assert_difference -> { DemoRequest.count }, 1 do
          post demo_requests_path, params: { demo_request: valid_params }
        end
        assert_response :see_other
      end
    ensure
      DemoRequestMailer.define_singleton_method(:notify, original_notify)
    end
  end

  test "POST invalide répond 422, réaffiche la landing avec les erreurs et les valeurs saisies" do
    assert_no_difference -> { DemoRequest.count } do
      post demo_requests_path, params: {
        demo_request: { restaurant_name: "Kebab du Coin", city: "", contact: "abc", message: "", consent: "0" }
      }
    end

    assert_response :unprocessable_entity
    assert_includes response.body, "Merci de corriger les champs ci-dessous."
    assert_includes response.body, "Indiquez votre ville."
    assert_includes response.body, "Ce contact ne semble pas valide."
    assert_includes response.body, "Merci de cocher la case pour que nous puissions vous recontacter."
    # Valeurs saisies conservées.
    assert_select "input[name='demo_request[restaurant_name]'][value='Kebab du Coin']"
    # Le formulaire est bien relié aux erreurs.
    assert_select "input[name='demo_request[city]'][aria-invalid='true']"
  end

  test "honeypot rempli : succès factice, aucune écriture, aucun e-mail" do
    with_env("DEMO_NOTIFICATION_EMAIL" => "demo@bipcarte.fr") do
      assert_no_difference -> { DemoRequest.count } do
        assert_no_enqueued_emails do
          post demo_requests_path, params: { demo_request: valid_params(site_web: "https://spam.example") }
        end
      end
    end

    assert_response :see_other
    assert_redirected_to "/#demo"
    assert_equal SUCCESS_MESSAGE, flash[:notice]
  end

  test "rate-limit : 5 demandes acceptées par IP, la 6e est redirigée avec une alerte" do
    with_env("DEMO_NOTIFICATION_EMAIL" => nil, "LANDING_CONTACT_EMAIL" => "demo@bipcarte.fr") do
      5.times do |i|
        post demo_requests_path, params: { demo_request: valid_params(restaurant_name: "Resto #{i}") }
        assert_response :see_other
      end

      assert_no_difference -> { DemoRequest.count } do
        post demo_requests_path, params: { demo_request: valid_params(restaurant_name: "Resto 6") }
      end

      assert_response :see_other
      assert_redirected_to "/#demo"
      expected_alert = "Vous avez envoyé trop de demandes récemment. " \
        "Réessayez dans quelques minutes ou écrivez-nous à demo@bipcarte.fr."
      assert_equal expected_alert, flash[:alert]

      follow_redirect!
      assert_includes response.body, expected_alert
    end
  end

  test "rate-limit : le compteur est propre à chaque IP" do
    with_env("DEMO_NOTIFICATION_EMAIL" => nil) do
      5.times do
        post demo_requests_path, params: { demo_request: valid_params }, env: { "REMOTE_ADDR" => "10.0.0.1" }
        assert_response :see_other
      end

      post demo_requests_path, params: { demo_request: valid_params }, env: { "REMOTE_ADDR" => "10.0.0.1" }
      assert_response :see_other
      assert flash[:alert].present?

      assert_difference -> { DemoRequest.count }, 1 do
        post demo_requests_path, params: { demo_request: valid_params }, env: { "REMOTE_ADDR" => "10.0.0.2" }
      end
      assert_response :see_other
      assert_equal SUCCESS_MESSAGE, flash[:notice]
    end
  end

  test "POST sans jeton CSRF est refusé quand la protection CSRF est active" do
    previous = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true

    assert_no_difference -> { DemoRequest.count } do
      post demo_requests_path, params: { demo_request: valid_params }
    end
    assert_response :unprocessable_entity
  ensure
    ActionController::Base.allow_forgery_protection = previous
  end

  private
    def with_env(vars)
      previous = ENV.to_h.slice(*vars.keys)
      vars.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
      yield
    ensure
      vars.each_key { |key| previous.key?(key) ? ENV[key] = previous[key] : ENV.delete(key) }
    end
end
