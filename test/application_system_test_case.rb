require "test_helper"
require_relative "support/bipcarte_chrome_test_setup"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  # Parcours sans JavaScript (squelette M0) : Capybara::RackTest, rapide et sans
  # navigateur en CI. Passer à driven_by :selenium, using: :headless_chrome dès
  # qu'une interaction Hotwire/Stimulus devra être exercée.
  driven_by :rack_test

  private
    def ui_sign_in_as_admin(user: users(:admin), password: AuthenticationHelper::TEST_PASSWORD)
      visit "/admin/login"
      fill_in "Email", with: user.email_address
      fill_in "Mot de passe", with: password
      click_button "Se connecter"
      assert_current_path "/admin"
    end
end
