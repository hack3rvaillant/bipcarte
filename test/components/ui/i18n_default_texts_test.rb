require "components/component_test_case"

# Garde i18n des composants UI partagés (COM-100) : leurs libellés par défaut
# et textes internes viennent de config/locales/fr-FR.yml (bipcarte.ui.*).
# Les littéraux attendus sont figés ici : modifier le YAML ou le rendu casse
# ces tests (pas de comparaison tautologique au seul I18n.t).
module Ui
  class I18nDefaultTextsTest < ComponentTestCase
    test "EmptyStateComponent : titre par défaut en i18n" do
      assert_equal "Rien à afficher pour le moment", I18n.t("bipcarte.ui.empty_state.default_title")

      render_inline(EmptyStateComponent.new)

      assert_text "Rien à afficher pour le moment"
    end

    test "FormErrorsComponent : titre par défaut en i18n" do
      assert_equal "Le formulaire contient des erreurs :", I18n.t("bipcarte.ui.form_errors.default_title")

      user = DemoRequest.new
      user.valid?

      render_inline(FormErrorsComponent.new(object: user))

      assert_selector ".bip-form-errors__title", text: "Le formulaire contient des erreurs :"
    end

    test "SpinnerComponent : libellé par défaut en i18n" do
      assert_equal "Chargement…", I18n.t("bipcarte.ui.spinner.label")

      render_inline(SpinnerComponent.new)
      assert_selector "[role='status'] span", text: "Chargement…"

      render_inline(SpinnerComponent.new(label: ""))
      assert_selector "[role='status'] span.sr-only", text: "Chargement…"
    end

    test "SkeletonComponent : libellé par défaut en i18n" do
      assert_equal "Chargement en cours…", I18n.t("bipcarte.ui.skeleton.label")

      render_inline(SkeletonComponent.new)

      assert_selector "[role='status'][aria-label='Chargement en cours…']"
    end

    test "TableComponent : titre vide par défaut en i18n" do
      assert_equal "Aucune donnée", I18n.t("bipcarte.ui.table.empty_title")

      render_inline(TableComponent.new(headers: [ "Nom" ], rows: []))

      assert_text "Aucune donnée"
    end

    test "BottomSheetComponent et ModalComponent : bouton Fermer en i18n" do
      assert_equal "Fermer", I18n.t("bipcarte.ui.bottom_sheet.close")
      assert_equal "Fermer", I18n.t("bipcarte.ui.modal.close")

      render_inline(BottomSheetComponent.new)
      assert_selector "button[type='submit'][aria-label='Fermer']"

      render_inline(ModalComponent.new)
      assert_selector "button[type='submit'][aria-label='Fermer']"
    end

    test "LegalFooterComponent : liens et signature en i18n" do
      assert_equal "Informations légales", I18n.t("bipcarte.ui.legal_footer.nav_label")
      assert_equal "Mentions légales", I18n.t("bipcarte.ui.legal_footer.mentions_legales")
      assert_equal "Bipcarte — commande à table par QR code pour restaurants indépendants.",
                   I18n.t("bipcarte.ui.legal_footer.tagline")

      render_inline(LegalFooterComponent.new)

      assert_selector "nav[aria-label='Informations légales']"
      assert_link "Mentions légales"
      assert_includes rendered_content,
                      "Bipcarte — commande à table par QR code pour restaurants indépendants."
    end

    test "NetworkBannerComponent : textes en i18n" do
      assert_equal "Connexion perdue", I18n.t("bipcarte.ui.network_banner.title")
      assert_equal "Vos données restent affichées. Vérifiez votre réseau puis réessayez.",
                   I18n.t("bipcarte.ui.network_banner.message")
      assert_equal "Réessayer", I18n.t("bipcarte.ui.network_banner.retry")

      render_inline(NetworkBannerComponent.new)

      assert_includes rendered_content, "Connexion perdue"
      assert_includes rendered_content,
                      "Vos données restent affichées. Vérifiez votre réseau puis réessayez."
      assert_selector "button", text: "Réessayer", visible: :all
    end

    test "OrderNumberComponent et PriceComponent : libellés en i18n" do
      assert_equal "Commande", I18n.t("bipcarte.ui.order_number.default_label")
      assert_equal "TTC", I18n.t("bipcarte.ui.price.ttc")

      render_inline(OrderNumberComponent.new)
      assert_text "Commande"

      render_inline(PriceComponent.new(amount: 8.5, ttc: true))
      assert_selector "span.text-xs", text: "TTC"
    end

    test "PrintTicketComponent : note et valeurs par défaut en i18n" do
      assert_equal "Table 7", I18n.t("bipcarte.ui.print_ticket.default_table")
      assert_equal "Tour 1", I18n.t("bipcarte.ui.print_ticket.default_round")
      assert_equal "Grillade", I18n.t("bipcarte.ui.print_ticket.default_station")
      assert_equal "NOTE : %{note}", I18n.t("bipcarte.ui.print_ticket.note")

      render_inline(PrintTicketComponent.new(lines: [ { qty: 1, name: "Kebab", note: "sans oignons" } ]))

      assert_includes rendered_content, "Table 7"
      assert_includes rendered_content, "Tour 1"
      assert_includes rendered_content, "Grillade"
      assert_text "NOTE : sans oignons"
    end

    test "QuantityStepperComponent : libellés d'accessibilité en i18n" do
      assert_equal "Quantité", I18n.t("bipcarte.ui.quantity_stepper.default_label")
      assert_equal "Diminuer la quantité", I18n.t("bipcarte.ui.quantity_stepper.decrement")
      assert_equal "Augmenter la quantité", I18n.t("bipcarte.ui.quantity_stepper.increment")

      render_inline(QuantityStepperComponent.new)

      assert_selector "div[role='group'][aria-label='Quantité']"
      assert_selector "button[aria-label='Diminuer la quantité']"
      assert_selector "button[aria-label='Augmenter la quantité']"
    end

    test "TabsComponent et TopbarComponent : libellés par défaut en i18n" do
      assert_equal "Filtres", I18n.t("bipcarte.ui.tabs.default_label")
      assert_equal "Bipcarte", I18n.t("bipcarte.ui.topbar.default_title")

      render_inline(TabsComponent.new)
      assert_selector "nav[aria-label='Filtres']"

      render_inline(TopbarComponent.new)
      assert_selector "header p", text: "Bipcarte"
    end

    test "StatusPillComponent : statuts en i18n" do
      {
        received: "Reçue",
        preparing: "En préparation",
        ready: "Prête",
        served: "Servie"
      }.each do |status, label|
        assert_equal label, I18n.t("bipcarte.orders.statuses.#{status}")

        render_inline(StatusPillComponent.new(status: status))

        assert_selector "span", text: label
      end
    end

    # Garde : une clé = une chaîne (docs/architecture/i18n.md §3). Les libellés de
    # statut vivent uniquement sous bipcarte.orders.statuses.* ; le namespace
    # bipcarte.statuses.* ne doit pas réapparaître en doublon.
    test "aucun doublon de statuts sous bipcarte.statuses.*" do
      assert_not I18n.exists?("bipcarte.statuses.received")
      assert_equal "received", I18n.t("bipcarte.statuses.received", default: "received")
      assert_equal "Reçue", I18n.t("bipcarte.orders.statuses.received")
    end
  end
end
