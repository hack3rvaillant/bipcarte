module Ui
  # Récapitulatif après injection du jeu de données de démo (T2 / COM-129) :
  # nombre de catégories / plats / tables créés et total, ou message clair si
  # le jeu était déjà présent.
  class DemoDataSummaryComponent < ViewComponent::Base
    def initialize(summary:)
      @summary = summary.to_h.symbolize_keys
    end

    def created_anything?
      [ @summary[:created_categories], @summary[:created_menu_items], @summary[:created_tables] ].any?(&:positive?)
    end

    def status
      created_anything? ? :created : :already_present
    end

    def heading
      if created_anything?
        t("bipcarte.admin.demo_data.summary.created.heading")
      else
        t("bipcarte.admin.demo_data.summary.already_present.heading")
      end
    end

    def message
      if created_anything?
        t(
          "bipcarte.admin.demo_data.summary.created.message",
          created_categories: @summary[:created_categories],
          created_menu_items: @summary[:created_menu_items],
          created_tables: @summary[:created_tables],
          total_categories: @summary[:total_categories],
          total_menu_items: @summary[:total_menu_items],
          total_tables: @summary[:total_tables]
        )
      else
        t(
          "bipcarte.admin.demo_data.summary.already_present.message",
          total_categories: @summary[:total_categories],
          total_menu_items: @summary[:total_menu_items],
          total_tables: @summary[:total_tables]
        )
      end
    end
  end
end
