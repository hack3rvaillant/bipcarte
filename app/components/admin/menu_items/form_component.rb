module Admin
  module MenuItems
    # Formulaire plat (new/edit) — ex-partial admin/menu_items/_form.
    class FormComponent < ViewComponent::Base
      attr_reader :menu_item

      def initialize(menu_item:)
        @menu_item = menu_item
      end
    end
  end
end
