require "components/component_test_case"

module Ui
  class RegistrationFormComponentTest < ComponentTestCase
    test "rend le formulaire complet sans champ slug" do
      render_inline(RegistrationFormComponent.new(registration: Registration.new))

      assert_selector "form[action='/inscription'][method='post']"
      assert_selector "label[for='registration_restaurant_name']", text: "Nom du restaurant"
      assert_selector "input#registration_restaurant_name[name='registration[restaurant_name]'][required]"
      assert_selector "input#registration_email_address[name='registration[email_address]'][type='email']"
      assert_selector "input#registration_password[name='registration[password]'][type='password']"
      assert_selector "input#registration_password_confirmation[name='registration[password_confirmation]'][type='password']"
      assert_selector "input[name*='slug']", count: 0
      assert_selector "input[type='submit'][value='Créer mon restaurant']"
    end

    test "affiche les erreurs de validation avec liens vers les champs" do
      registration = Registration.new(restaurant_name: "", email_address: "deja@example.com",
        password: "court", password_confirmation: "différent")
      registration.valid?

      render_inline(RegistrationFormComponent.new(registration: registration))

      assert_selector ".bip-form-errors[role='alert']"
      assert_selector ".bip-form-errors a[href='#registration_restaurant_name']"
      assert_selector ".bip-form-errors a[href='#registration_password']"
      assert_selector ".bip-form-errors a[href='#registration_password_confirmation']"
      assert_selector "#registration_restaurant_name-error"
      assert_selector "#registration_password-error"
      assert_selector "#registration_password_confirmation-error"
    end
  end
end
