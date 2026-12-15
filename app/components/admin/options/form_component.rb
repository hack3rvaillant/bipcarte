module Admin
  module Options
    # Formulaire option (new/edit) — ex-partial admin/options/_form.
    class FormComponent < ViewComponent::Base
      attr_reader :menu_item, :option_group, :option

      def initialize(menu_item:, option_group:, option:)
        @menu_item = menu_item
        @option_group = option_group
        @option = option
      end
    end
  end
end
