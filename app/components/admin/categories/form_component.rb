module Admin
  module Categories
    # Formulaire catégorie (new/edit) — ex-partial admin/categories/_form.
    class FormComponent < ViewComponent::Base
      attr_reader :category

      def initialize(category:)
        @category = category
      end
    end
  end
end
