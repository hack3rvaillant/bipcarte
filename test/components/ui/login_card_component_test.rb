require "components/component_test_case"

module Ui
  class LoginCardComponentTest < ComponentTestCase
    test "carte centrée avec logo, titre et sous-titre" do
      render_inline(LoginCardComponent.new(title: "Connexion", subtitle: "Espace gérant.")) do
        "<form></form>".html_safe
      end

      assert_selector "section.login-card.rounded-xl.border.bg-bg.p-6.shadow-modal"
      assert_selector "img[alt='Bipcarte'][src*='bipcarte-logo-clair']"
      assert_selector "h1.text-xl.font-bold", text: "Connexion"
      assert_selector "p.text-sm.text-ink-soft", text: "Espace gérant."
      assert_selector "form"
    end

    test "sans sous-titre" do
      render_inline(LoginCardComponent.new(title: "Trop de tentatives"))

      assert_selector "h1", text: "Trop de tentatives"
      assert_no_selector "p.text-ink-soft"
    end
  end
end
