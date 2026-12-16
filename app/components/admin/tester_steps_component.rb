module Admin
  # Mode d'emploi en 3 étapes de la page Tester (T3 / COM-131). Les clés i18n
  # sont référencées littéralement (garde-fou i18n COM-103).
  class TesterStepsComponent < ViewComponent::Base
    def steps
      [
        { number: 1,
          title: I18n.t("bipcarte.admin.tester.steps.items.scan.title"),
          description: I18n.t("bipcarte.admin.tester.steps.items.scan.description") },
        { number: 2,
          title: I18n.t("bipcarte.admin.tester.steps.items.kitchen.title"),
          description: I18n.t("bipcarte.admin.tester.steps.items.kitchen.description") },
        { number: 3,
          title: I18n.t("bipcarte.admin.tester.steps.items.watch.title"),
          description: I18n.t("bipcarte.admin.tester.steps.items.watch.description") }
      ]
    end
  end
end
