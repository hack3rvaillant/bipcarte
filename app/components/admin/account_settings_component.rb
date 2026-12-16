module Admin
  # Page « Mon compte » du back-office (COM-130) : informations du restaurant
  # connecté et suppression self-service définitive (confirmation par mot de
  # passe actuel). Le formulaire cible toujours /admin/account (jamais un id de
  # restaurant dans l'URL) : la suppression est scopée sur Current.restaurant.
  class AccountSettingsComponent < ViewComponent::Base
    attr_reader :restaurant, :user, :action_url

    def initialize(restaurant:, user:, action_url:)
      @restaurant = restaurant
      @user = user
      @action_url = action_url
    end

    def trial_ends_label
      I18n.l(restaurant.trial_ends_at.to_date, format: :long)
    end
  end
end
