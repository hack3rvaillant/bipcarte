module Admin
  # Bandeau d'erreurs partagé par les formulaires admin (ex-partial admin/shared/_errors).
  class FormErrorsComponent < ViewComponent::Base
    attr_reader :object

    def initialize(object:)
      @object = object
    end
  end
end
