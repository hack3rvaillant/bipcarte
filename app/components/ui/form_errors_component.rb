module Ui
  # Résumé d'erreurs de formulaire unifié (COM-67) : remplace les blocs
  # `.form-errors`, `.error-messages` et le partial `admin/shared/_errors`.
  # Chaque erreur de champ renvoie vers le champ concerné (id généré par
  # form_with : "<param_key>_<attribut>") ; le résumé reçoit le focus via
  # le contrôleur Stimulus `form-errors`.
  class FormErrorsComponent < ViewComponent::Base
    Entry = Struct.new(:message, :anchor, keyword_init: true)

    attr_reader :object, :title

    def initialize(object:, title: "Le formulaire contient des erreurs :")
      @object = object
      @title = title
    end

    def errors?
      object.errors.any?
    end

    def entries
      object.errors.map do |error|
        Entry.new(message: error.full_message, anchor: anchor_for(error.attribute))
      end
    end

    private
      def anchor_for(attribute)
        return nil if attribute.blank? || attribute.to_sym == :base

        "#{object.model_name.param_key}_#{attribute}"
      end
  end
end
