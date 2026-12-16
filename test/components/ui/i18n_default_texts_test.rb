require "components/component_test_case"

# Garde i18n des composants UI partagés (COM-100) : leurs libellés par défaut
# et textes internes viennent de config/locales/fr-FR.yml (bipcarte.ui.*).
# Les littéraux attendus sont figés ici : modifier, vider ou ajouter une clé
# du YAML casse ces tests (pas de comparaison tautologique au seul I18n.t).
module Ui
  class I18nDefaultTextsTest < ComponentTestCase
    LITERALS = {
      "bipcarte.ui.bottom_sheet.close" => "Fermer",
      "bipcarte.ui.breadcrumb.aria" => "Fil d'Ariane",
      "bipcarte.ui.empty_state.default_title" => "Rien à afficher pour le moment",
      "bipcarte.ui.form_errors.default_title" => "Le formulaire contient des erreurs :",
      "bipcarte.ui.legal_footer.nav_label" => "Informations légales",
      "bipcarte.ui.legal_footer.mentions_legales" => "Mentions légales",
      "bipcarte.ui.legal_footer.cgv" => "CGV",
      "bipcarte.ui.legal_footer.cgu" => "CGU",
      "bipcarte.ui.legal_footer.privacy" => "Politique de confidentialité",
      "bipcarte.ui.legal_footer.cookies" => "Cookies",
      "bipcarte.ui.legal_footer.tagline" =>
        "Bipcarte — commande à table par QR code pour restaurants indépendants.",
      "bipcarte.ui.modal.close" => "Fermer",
      "bipcarte.ui.network_banner.title" => "Connexion perdue",
      "bipcarte.ui.network_banner.message" =>
        "Vos données restent affichées. Vérifiez votre réseau puis réessayez.",
      "bipcarte.ui.network_banner.retry" => "Réessayer",
      "bipcarte.ui.order_number.default_label" => "Commande",
      "bipcarte.ui.password_visibility.show" => "Afficher le mot de passe",
      "bipcarte.ui.password_visibility.hide" => "Masquer le mot de passe",
      "bipcarte.ui.price.ttc" => "TTC",
      "bipcarte.ui.print_ticket.note" => "NOTE : %{note}",
      "bipcarte.ui.print_ticket.default_table" => "Table 7",
      "bipcarte.ui.print_ticket.default_round" => "Tour 1",
      "bipcarte.ui.print_ticket.default_station" => "Grillade",
      "bipcarte.ui.quantity_stepper.decrement" => "Diminuer la quantité",
      "bipcarte.ui.quantity_stepper.increment" => "Augmenter la quantité",
      "bipcarte.ui.quantity_stepper.default_label" => "Quantité",
      "bipcarte.ui.skeleton.label" => "Chargement en cours…",
      "bipcarte.ui.spinner.label" => "Chargement…",
      "bipcarte.ui.table.empty_title" => "Aucune donnée",
      "bipcarte.ui.tabs.default_label" => "Filtres",
      "bipcarte.ui.topbar.default_title" => "Bipcarte",
      "bipcarte.ui.topbar.default_back_label" => "Retour"
    }.freeze

    test "tous les littéraux de bipcarte.ui.* sont figés et exhaustifs" do
      LITERALS.each do |key, literal|
        assert_equal literal, I18n.t(key), "Littéral modifié pour #{key}"
      end

      assert_equal LITERALS.keys.sort, leaf_keys("bipcarte.ui").sort,
                   "Une clé bipcarte.ui.* a été ajoutée ou retirée sans être figée ici"
    end

    test "EmptyStateComponent : titre par défaut en i18n" do
      render_inline(EmptyStateComponent.new)

      assert_text "Rien à afficher pour le moment"
    end

    test "FormErrorsComponent : titre par défaut en i18n" do
      user = DemoRequest.new
      user.valid?

      render_inline(FormErrorsComponent.new(object: user))

      assert_selector ".bip-form-errors__title", text: "Le formulaire contient des erreurs :"
    end

    test "SpinnerComponent : libellé par défaut en i18n" do
      render_inline(SpinnerComponent.new)
      assert_selector "[role='status'] span", text: "Chargement…"

      render_inline(SpinnerComponent.new(label: ""))
      assert_selector "[role='status'] span.sr-only", text: "Chargement…"
    end

    test "SkeletonComponent : libellé par défaut en i18n" do
      render_inline(SkeletonComponent.new)

      assert_selector "[role='status'][aria-label='Chargement en cours…']"
    end

    test "TableComponent : titre vide par défaut en i18n" do
      render_inline(TableComponent.new(headers: [ "Nom" ], rows: []))

      assert_text "Aucune donnée"
    end

    test "BottomSheetComponent et ModalComponent : bouton Fermer en i18n" do
      render_inline(BottomSheetComponent.new)
      assert_selector "button[type='submit'][aria-label='Fermer']"

      render_inline(ModalComponent.new)
      assert_selector "button[type='submit'][aria-label='Fermer']"
    end

    test "LegalFooterComponent : liens et signature en i18n" do
      render_inline(LegalFooterComponent.new)

      assert_selector "nav[aria-label='Informations légales']"
      assert_link "Mentions légales"
      assert_includes rendered_content,
                      "Bipcarte — commande à table par QR code pour restaurants indépendants."
    end

    test "NetworkBannerComponent : textes en i18n" do
      render_inline(NetworkBannerComponent.new)

      assert_includes rendered_content, "Connexion perdue"
      assert_includes rendered_content,
                      "Vos données restent affichées. Vérifiez votre réseau puis réessayez."
      assert_selector "button", text: "Réessayer", visible: :all
    end

    test "OrderNumberComponent et PriceComponent : libellés en i18n" do
      render_inline(OrderNumberComponent.new)
      assert_text "Commande"

      render_inline(PriceComponent.new(amount: 8.5, ttc: true))
      assert_selector "span.text-xs", text: "TTC"
    end

    test "PrintTicketComponent : note et valeurs par défaut en i18n" do
      render_inline(PrintTicketComponent.new(lines: [ { qty: 1, name: "Kebab", note: "sans oignons" } ]))

      assert_includes rendered_content, "Table 7"
      assert_includes rendered_content, "Tour 1"
      assert_includes rendered_content, "Grillade"
      assert_text "NOTE : sans oignons"
    end

    test "QuantityStepperComponent : libellés d'accessibilité en i18n" do
      render_inline(QuantityStepperComponent.new)

      assert_selector "div[role='group'][aria-label='Quantité']"
      assert_selector "button[aria-label='Diminuer la quantité']"
      assert_selector "button[aria-label='Augmenter la quantité']"
    end

    test "TabsComponent et TopbarComponent : libellés par défaut en i18n" do
      render_inline(TabsComponent.new)
      assert_selector "nav[aria-label='Filtres']"

      render_inline(TopbarComponent.new)
      assert_selector "header p", text: "Bipcarte"
    end

    test "TopbarComponent : libellé retour par défaut en i18n, sans écraser l'appelant" do
      render_inline(TopbarComponent.new(back_href: "/carte"))
      assert_selector "a[href='/carte'][aria-label='Retour']"

      render_inline(TopbarComponent.new(back_href: "/carte", back_label: "Retour à la carte"))
      assert_selector "a[href='/carte'][aria-label='Retour à la carte']"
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

    private
      def leaf_keys(prefix)
        node = I18n.t(prefix)
        flatten_keys(prefix, node)
      end

      def flatten_keys(prefix, node)
        return [ prefix ] unless node.is_a?(Hash)

        node.flat_map { |key, value| flatten_keys("#{prefix}.#{key}", value) }
      end
  end
end
