module Admin
  module OptionGroups
    # Formulaire groupe d'options (new/edit) — ex-partial admin/option_groups/_form.
    class FormComponent < ViewComponent::Base
      attr_reader :menu_item, :option_group

      def initialize(menu_item:, option_group:)
        @menu_item = menu_item
        @option_group = option_group
      end
    end
  end
end
