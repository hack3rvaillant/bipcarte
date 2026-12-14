module Admin
  module Tables
    # Formulaire table (new/edit) — ex-partial admin/tables/_form.
    class FormComponent < ViewComponent::Base
      attr_reader :table

      def initialize(table:)
        @table = table
      end
    end
  end
end
