module Admin
  # Bascule du mode de service (COM-152) : PATCH /admin/service_mode, réservé au
  # gérant connecté (BaseController), scopé sur Current.restaurant. Les deux
  # modes sont exclusifs ; le changement s'applique immédiatement, y compris aux
  # commandes en cours (aucune commande ne fige le mode).
  class ServiceModesController < BaseController
    def update
      if current_restaurant.update(service_mode: params[:service_mode])
        redirect_to admin_root_path,
          notice: t("bipcarte.flash.admin.service_modes.updated", mode: current_restaurant.service_mode_label),
          status: :see_other
      else
        redirect_to admin_root_path,
          alert: t("bipcarte.flash.admin.service_modes.invalid"),
          status: :see_other
      end
    end
  end
end
