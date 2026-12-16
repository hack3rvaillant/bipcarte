require "components/component_test_case"

module Ui
  class PasswordInputComponentTest < ComponentTestCase
    test "champ mot de passe et bouton d'affichage accessible" do
      render_inline(PasswordInputComponent.new(name: "password", label: "Mot de passe",
                                               required: true, autocomplete: "current-password",
                                               describedby: "login-error"))

      assert_selector "div[data-controller='password-visibility'][data-password-visibility-show-label-value='Afficher le mot de passe'][data-password-visibility-hide-label-value='Masquer le mot de passe']"
      assert_selector "label[for='password']", text: "Mot de passe"
      assert_selector "input#password[type='password'][name='password'][required][autocomplete='current-password'][aria-describedby='login-error'][data-password-visibility-target='input']"
      assert_selector "button[type='button'][aria-pressed='false'][aria-controls='password'][data-password-visibility-target='toggle'][data-action='password-visibility#toggle'].min-h-11", text: "Afficher le mot de passe"
    end

    test "libellés personnalisables du bouton" do
      render_inline(PasswordInputComponent.new(name: "password", label: "Mot de passe",
                                               show_label: "Voir SONDE", hide_label: "Cacher SONDE"))

      assert_selector "div[data-password-visibility-show-label-value='Voir SONDE'][data-password-visibility-hide-label-value='Cacher SONDE']"
      assert_selector "button[type='button']", text: "Voir SONDE"
    end

    test "le bouton n'est pas un submit et reste hors du champ" do
      render_inline(PasswordInputComponent.new(name: "password", label: "Mot de passe", autofocus: true))

      assert_selector "input#password[autofocus]"
      assert_selector "button[type='button']"
      assert_no_selector "button[type='submit']"
    end
  end
end
