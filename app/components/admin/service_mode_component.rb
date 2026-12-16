module Admin
  # Carte de bascule du mode de service (COM-152) sur le tableau de bord :
  # deux modes exclusifs (`comptoir` / `service_table`), libellés clairs et
  # rappel que le changement s'applique immédiatement, y compris aux commandes
  # en cours. Le formulaire cible toujours /admin/service_mode (scopé sur
  # Current.restaurant, jamais d'id d'URL).
  class ServiceModeComponent < ViewComponent::Base
    attr_reader :restaurant, :action_url

    def initialize(restaurant:, action_url:)
      @restaurant = restaurant
      @action_url = action_url
    end

    def current_mode_label
      I18n.t("bipcarte.admin.service_mode_component.current_mode", mode: restaurant.service_mode_label)
    end
  end
end
