require "components/component_test_case"

module Ui
  class PasswordInputComponentTest < ComponentTestCase
    test "champ mot de passe et bouton d'affichage accessible" do
      render_inline(PasswordInputComponent.new(name: "password", label: "Mot de passe",
                                               required: true, autocomplete: "current-password",
                                               describedby: "login-error"))

      assert_selector "div[data-controller='password-visibility']"
      assert_selector "label[for='password']", text: "Mot de passe"
      assert_selector "input#password[type='password'][name='password'][required][autocomplete='current-password'][aria-describedby='login-error'][data-password-visibility-target='input']"
      assert_selector "button[type='button'][aria-pressed='false'][aria-controls='password'][data-password-visibility-target='toggle'][data-action='password-visibility#toggle'].min-h-11", text: "Afficher le mot de passe"
    end

    test "le bouton n'est pas un submit et reste hors du champ" do
      render_inline(PasswordInputComponent.new(name: "password", label: "Mot de passe", autofocus: true))

      assert_selector "input#password[autofocus]"
      assert_selector "button[type='button']"
      assert_no_selector "button[type='submit']"
    end
  end
end
