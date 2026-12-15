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

    # Surbrillance ambre purement visuelle (aucune règle de validation nouvelle) :
    # un plat dont le nom ou le prix manque est signalé « à vérifier ».
    def item_needs_review?(item)
      item["needs_review"] == true || item["name"].to_s.strip.blank? || item["price_cents"].nil?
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
