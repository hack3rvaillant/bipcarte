require "test_helper"
require_relative "support/bipcarte_chrome_test_setup"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  # Parcours sans JavaScript (squelette M0) : Capybara::RackTest, rapide et sans
  # navigateur en CI. Passer à driven_by :selenium, using: :headless_chrome dès
  # qu'une interaction Hotwire/Stimulus devra être exercée.
  driven_by :rack_test
end
