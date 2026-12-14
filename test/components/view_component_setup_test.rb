require "components/component_test_case"

# Socle ViewComponent (décision board du 14/12/2026, COM-68) :
# vérifie que `render_inline` et les matchers Capybara sont disponibles dans
# les tests de composants. Voir docs/architecture/vues-viewcomponents.md.
class ViewComponentSetupTest < ComponentTestCase
  class GreetingComponent < ViewComponent::Base
    def call
      tag.p("Bonjour", class: "bip-greeting")
    end
  end

  test "render_inline rend un composant et expose les matchers Capybara" do
    render_inline(GreetingComponent.new)

    assert_selector "p.bip-greeting", text: "Bonjour"
  end

  test "la gem view_component est en 4.25 ou plus" do
    assert_operator Gem::Version.new(ViewComponent::VERSION::STRING), :>=, Gem::Version.new("4.25")
  end

  test "ViewComponent::TestHelpers n'est pas inclus dans ActiveSupport::TestCase" do
    refute ActiveSupport::TestCase.include?(ViewComponent::TestHelpers),
           "ViewComponent::TestHelpers redéfinit #page et casserait les tests système"
  end
end
