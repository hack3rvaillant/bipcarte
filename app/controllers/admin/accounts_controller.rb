module Admin
  # Page compte/paramètres (COM-130) : le gérant peut supprimer lui-même son
  # compte et toutes les données de son restaurant, après confirmation de son
  # mot de passe actuel. Toujours scopé sur Current.restaurant (aucun id
  # d'URL) ; la suppression est atomique (RestaurantPurge), puis déconnexion et
  # redirection vers la landing avec notice.
  class AccountsController < BaseController
    def show
      @restaurant = current_restaurant
      @user = Current.user
    end

    def destroy
      @restaurant = current_restaurant
      @user = Current.user

      unless @user.authenticate(params[:password].to_s)
        flash.now[:alert] = t("bipcarte.flash.admin.accounts.invalid_password")
        return render :show, status: :unprocessable_entity
      end

      RestaurantPurge.new(@restaurant).call
      terminate_session
      redirect_to root_path, notice: t("bipcarte.flash.admin.accounts.destroyed"), status: :see_other
    end
  end
end
