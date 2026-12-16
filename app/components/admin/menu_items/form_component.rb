module Admin
  module MenuItems
    # Formulaire plat (new/edit) — ex-partial admin/menu_items/_form.
    # Champs du design system (Ui::InputComponent / TextareaComponent), labels
    # et allergènes en chips tactiles, poste en segments, zone photo avec
    # aperçu, barre d'actions collante sur mobile.
    class FormComponent < ViewComponent::Base
      attr_reader :menu_item

      def initialize(menu_item:)
        @menu_item = menu_item
      end

      def input_id(attribute)
        "menu_item_#{attribute}"
      end

      def field_error(attribute)
        menu_item.errors[attribute].first
      end

      def labels_options
        MenuItem::LABELS.map { |code| [ code, MenuItem::LABEL_NAMES.fetch(code, code) ] }
      end

      def allergens_options
        MenuItem::ALLERGENS.map { |code| [ code, MenuItem::ALLERGEN_LABELS.fetch(code, code) ] }
      end

      def station_label(station)
        station.capitalize
      end

      def selected_labels
        Array(menu_item.labels).map(&:to_s)
      end

      def selected_allergens
        Array(menu_item.allergens).map(&:to_s)
      end

      def photo?
        menu_item.photo.attached?
      end

      def persisted?
        menu_item.persisted?
      end

      def previewable_photo?
        persisted? && photo?
      end

      def submit_label
        persisted? ? I18n.t("bipcarte.admin.menu_items.form.update") : I18n.t("bipcarte.admin.menu_items.form.create")
      end
    end
  end
end
