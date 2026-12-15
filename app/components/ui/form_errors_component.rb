module Ui
  # Résumé d'erreurs de formulaire unifié (COM-67) : remplace les blocs
  # `.form-errors`, `.error-messages` et le partial `admin/shared/_errors`.
  # Chaque erreur de champ renvoie vers le champ concerné ; l'id cible est
  # par défaut "<param_key>_<attribut>" (convention form_with) et peut être
  # surchargé par `field_anchors` quand l'attribut d'erreur diffère de l'id
  # du champ (ex. price_cents → menu_item_price_euros) ou pour supprimer un
  # lien quand aucun champ n'existe (valeur nil). Le résumé reçoit le focus
  # via le contrôleur Stimulus `form-errors`.
  class FormErrorsComponent < ViewComponent::Base
    Entry = Struct.new(:message, :anchor, keyword_init: true)

    attr_reader :object, :title, :field_anchors

    def initialize(object:, title: I18n.t("bipcarte.ui.form_errors.default_title"), field_anchors: {})
      @object = object
      @title = title
      @field_anchors = field_anchors.to_h.transform_keys(&:to_sym)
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

        key = attribute.to_sym
        return field_anchors[key] if field_anchors.key?(key)

        "#{object.model_name.param_key}_#{key}"
      end
  end
end
