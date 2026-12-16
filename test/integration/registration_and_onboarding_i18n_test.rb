require "test_helper"

# Garde-fou COM-128 : tous les libellés de l'inscription et de l'onboarding
# sont servis par les clés fr-FR de config/locales/fr-FR.yml.
class RegistrationAndOnboardingI18nTest < ActionDispatch::IntegrationTest
  def store_fr_fr(key, value)
    keys = key.split(".")
    leaf = keys.pop
    payload = keys.reverse.inject(leaf => value) { |acc, part| { part => acc } }
    I18n.backend.store_translations(:"fr-FR", payload)
  end

  def with_fr_fr_translation(key, value)
    assert I18n.exists?(key, :"fr-FR"), "clé #{key} absente de fr-FR"
    original = I18n.t(key)
    store_fr_fr(key, value)
    yield
  ensure
    store_fr_fr(key, original) unless original.nil?
  end

  test "inscription : titre, libellés et bouton proviennent des clés fr-FR" do
    with_fr_fr_translation("bipcarte.registrations.new.heading", "Inscription SONDE") do
      with_fr_fr_translation("bipcarte.registrations.form.restaurant_name_label", "Nom SONDE") do
        with_fr_fr_translation("bipcarte.registrations.form.submit", "Créer SONDE") do
          get inscription_path

          assert_response :success
          assert_select "h1", "Inscription SONDE"
          assert_select "label[for='registration_restaurant_name']", text: /Nom SONDE/
          assert_select "input[type='submit'][value='Créer SONDE']"
        end
      end
    end
  end

  test "onboarding : titre, libellés et CTA proviennent des clés fr-FR" do
    sign_in_as

    with_fr_fr_translation("bipcarte.admin.onboarding.heading", "Bienvenue SONDE %{restaurant}") do
      with_fr_fr_translation("bipcarte.admin.onboarding.restaurant.menu_cta", "Carte SONDE") do
        with_fr_fr_translation("bipcarte.admin.onboarding.steps.demo_cta", "Démo SONDE") do
          with_fr_fr_translation("bipcarte.admin.onboarding.steps.tester_cta", "Tester SONDE") do
            get admin_onboarding_path

            assert_response :success
            assert_select "h1", "Bienvenue SONDE Kebab du Coin"
            assert_select "a[href='/admin/menu']", text: /Carte SONDE/
            assert_select "form[action='/admin/demo_data'] button[type='submit']", text: "Démo SONDE"
            assert_select "a[href='/admin/tester']", text: "Tester SONDE"
          end
        end
      end
    end
  end
end
