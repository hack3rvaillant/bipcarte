require "components/component_test_case"
require "cgi"

# Garde i18n des composants UI partagés (COM-100) : leurs libellés par défaut
# et textes internes viennent de config/locales/fr-FR.yml (bipcarte.ui.*).
module Ui
  class I18nDefaultTextsTest < ComponentTestCase
    test "EmptyStateComponent : titre par défaut en i18n" do
      render_inline(EmptyStateComponent.new)

      assert_text I18n.t("bipcarte.ui.empty_state.default_title")
      assert_equal "Rien à afficher pour le moment", I18n.t("bipcarte.ui.empty_state.default_title")
    end

    test "FormErrorsComponent : titre par défaut en i18n" do
      user = DemoRequest.new
      user.valid?

      render_inline(FormErrorsComponent.new(object: user))

      assert_selector ".bip-form-errors__title", text: I18n.t("bipcarte.ui.form_errors.default_title")
    end

    test "SpinnerComponent : libellé par défaut en i18n" do
      render_inline(SpinnerComponent.new)

      assert_selector "[role='status'] span", text: I18n.t("bipcarte.ui.spinner.label")
      render_inline(SpinnerComponent.new(label: ""))

      assert_selector "[role='status'] span.sr-only", text: I18n.t("bipcarte.ui.spinner.label")
    end

    test "SkeletonComponent : libellé par défaut en i18n" do
      render_inline(SkeletonComponent.new)

      assert_selector "[role='status'][aria-label='#{I18n.t("bipcarte.ui.skeleton.label")}']"
    end

    test "TableComponent : titre vide par défaut en i18n" do
      render_inline(TableComponent.new(headers: [ "Nom" ], rows: []))

      assert_text I18n.t("bipcarte.ui.table.empty_title")
    end

    test "BottomSheetComponent et ModalComponent : bouton Fermer en i18n" do
      render_inline(BottomSheetComponent.new)
      assert_selector "button[type='submit'][aria-label='#{I18n.t("bipcarte.ui.bottom_sheet.close")}']"

      render_inline(ModalComponent.new)
      assert_selector "button[type='submit'][aria-label='#{I18n.t("bipcarte.ui.modal.close")}']"
    end

    test "LegalFooterComponent : liens et signature en i18n" do
      render_inline(LegalFooterComponent.new)

      assert_selector "nav[aria-label='#{I18n.t("bipcarte.ui.legal_footer.nav_label")}']"
      assert_link I18n.t("bipcarte.ui.legal_footer.mentions_legales")
      assert_includes rendered_content, I18n.t("bipcarte.ui.legal_footer.tagline")
    end

    test "NetworkBannerComponent : textes en i18n" do
      render_inline(NetworkBannerComponent.new)

      assert_includes rendered_content, I18n.t("bipcarte.ui.network_banner.title")
      assert_includes rendered_content, I18n.t("bipcarte.ui.network_banner.message")
      assert_selector "button", text: I18n.t("bipcarte.ui.network_banner.retry"), visible: :all
    end

    test "OrderNumberComponent et PriceComponent : libellés en i18n" do
      render_inline(OrderNumberComponent.new)
      assert_text I18n.t("bipcarte.ui.order_number.default_label")

      render_inline(PriceComponent.new(amount: 8.5, ttc: true))
      assert_selector "span.text-xs", text: I18n.t("bipcarte.ui.price.ttc")
    end

    test "PrintTicketComponent : note et valeurs par défaut en i18n" do
      render_inline(PrintTicketComponent.new(lines: [ { qty: 1, name: "Kebab", note: "sans oignons" } ]))

      assert_includes rendered_content, CGI.escapeHTML(I18n.t("bipcarte.ui.print_ticket.default_table"))
      assert_includes rendered_content, CGI.escapeHTML(I18n.t("bipcarte.ui.print_ticket.default_round"))
      assert_includes rendered_content, CGI.escapeHTML(I18n.t("bipcarte.ui.print_ticket.default_station"))
      assert_text I18n.t("bipcarte.ui.print_ticket.note", note: "sans oignons")
    end

    test "QuantityStepperComponent : libellés d'accessibilité en i18n" do
      render_inline(QuantityStepperComponent.new)

      assert_selector "div[role='group'][aria-label='#{I18n.t("bipcarte.ui.quantity_stepper.default_label")}']"
      assert_selector "button[aria-label='#{I18n.t("bipcarte.ui.quantity_stepper.decrement")}']"
      assert_selector "button[aria-label='#{I18n.t("bipcarte.ui.quantity_stepper.increment")}']"
    end

    test "TabsComponent et TopbarComponent : libellés par défaut en i18n" do
      render_inline(TabsComponent.new)
      assert_selector "nav[aria-label='#{I18n.t("bipcarte.ui.tabs.default_label")}']"

      render_inline(TopbarComponent.new)
      assert_selector "header p", text: I18n.t("bipcarte.ui.topbar.default_title")
    end

    test "StatusPillComponent : statuts en i18n" do
      %i[received preparing ready served].each do |status|
        render_inline(StatusPillComponent.new(status: status))

        assert_selector "span", text: I18n.t("bipcarte.orders.statuses.#{status}")
      end
    end
  end
end
