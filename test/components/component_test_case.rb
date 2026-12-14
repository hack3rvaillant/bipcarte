require "test_helper"
require "view_component/test_helpers"

# Base des tests unitaires de ViewComponents : render_inline + matchers Capybara
# (voir docs/architecture/vues-viewcomponents.md).
#
# L'inclusion est volontairement limitée à cette classe : inclure
# ViewComponent::TestHelpers dans ActiveSupport::TestCase redéfinit #page et
# casse les tests système (ActionDispatch::SystemTestCase), qui héritent de
# ActiveSupport::TestCase (Capybara::Queries::SelectorQuery : Unused parameters).
class ComponentTestCase < ActiveSupport::TestCase
  include ViewComponent::TestHelpers
end
