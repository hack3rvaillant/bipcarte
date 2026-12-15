module Admin
  # État d'un import de carte (ex-partial admin/menu_imports/_import_state).
  # Le rendu suit le statut : attente + polling, échec, brouillon éditable,
  # abandonné ou publié.
  class MenuImportStateComponent < ViewComponent::Base
    STATION_KEYS = %w[cuisine bar].freeze

    attr_reader :menu_import

    def initialize(menu_import:)
      @menu_import = menu_import
    end

    def categories
      @categories ||= Array(menu_import.draft["categories"])
    end

    def categories_count
      categories.size
    end

    def items_count
      categories.sum { |category| Array(category["items"]).size }
    end

    def summary
      "#{helpers.pluralize(items_count, "plat")} dans #{helpers.pluralize(categories_count, "catégorie")}"
    end

    def draft_empty?
      categories.empty?
    end

    def file_name
      menu_import.file.filename.to_s if menu_import.file.attached?
    end

    # Surbrillance ambre purement visuelle : délègue au prédicat partagé du
    # modèle MenuImport pour ne jamais diverger de la règle serveur.
    def item_needs_review?(item)
      MenuImport.item_needs_review?(item)
    end

    # Message concis pour la zone d'annonce dédiée (aria-live) : évite qu'un
    # lecteur d'écran relise tout le brouillon à chaque remplacement Turbo.
    ANNOUNCEMENT_KEYS = {
      analyzing: "bipcarte.admin.menu_imports.state.analyzing_announcement",
      failed: "bipcarte.admin.menu_imports.state.failed_title",
      draft_empty: "bipcarte.admin.menu_imports.state.draft_empty_announcement",
      draft_ready: "bipcarte.admin.menu_imports.state.draft_ready_announcement",
      abandoned: "bipcarte.admin.menu_imports.state.abandoned_announcement",
      published: "bipcarte.admin.menu_imports.state.published_announcement"
    }.freeze

    def announcement
      I18n.t(ANNOUNCEMENT_KEYS.fetch(announcement_key))
    end

    def announcement_key
      if menu_import.pending? || menu_import.processing?
        :analyzing
      elsif menu_import.failed?
        :failed
      elsif menu_import.draft?
        draft_empty? ? :draft_empty : :draft_ready
      elsif menu_import.abandoned?
        :abandoned
      else
        :published
      end
    end

    def any_review_field?
      categories.any? { |category| Array(category["items"]).any? { |item| item_needs_review?(item) } }
    end

    def price_value(item)
      return nil if item["price_cents"].nil?

      format("%.2f", item["price_cents"].to_i / 100.0).tr(".", ",")
    end

    def station_options
      STATION_KEYS.map { |key| [ helpers.station_label(key), key ] }
    end
  end
end
