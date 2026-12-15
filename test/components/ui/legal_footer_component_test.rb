require "components/component_test_case"

module Ui
  class LegalFooterComponentTest < ComponentTestCase
    test "rend le pied de page légal avec tous les liens" do
      render_inline(LegalFooterComponent.new)

      assert_selector "footer.legal-footer nav[aria-label='Informations légales']"
      assert_selector "footer.legal-footer a[href='#{Rails.application.routes.url_helpers.mentions_legales_path}']", text: "Mentions légales"
      assert_selector "footer.legal-footer a[href='#{Rails.application.routes.url_helpers.cgv_path}']", text: "CGV"
      assert_selector "footer.legal-footer a[href='#{Rails.application.routes.url_helpers.cgu_path}']", text: "CGU"
      assert_selector "footer.legal-footer a[href='#{Rails.application.routes.url_helpers.politique_confidentialite_path}']", text: "Politique de confidentialité"
      assert_selector "footer.legal-footer a[href='#{Rails.application.routes.url_helpers.cookies_path}']", text: "Cookies"
      assert_text "Bipcarte — commande à table par QR code pour restaurants indépendants."
    end
  end
end
