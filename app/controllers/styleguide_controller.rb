# Style guide vivant du design system Bipcarte (design/style-guide.md).
# Accessible en développement, en test et sur staging (déjà protégé par le Basic Auth
# si STAGING_PROTECTED=true). En production : 404 sauf pour un gérant connecté.
class StyleguideController < ApplicationController
  allow_unauthenticated_access

  layout "styleguide"

  before_action :restrict_in_production

  def index
  end

  private
    def restrict_in_production
      return unless Rails.env.production?

      head :not_found unless authenticated?
    end
end
