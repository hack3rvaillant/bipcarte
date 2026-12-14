class DisplayController < ApplicationController
  # Écran d'appel public pour l'instant ; sa protection sera tranchée en M2.
  allow_unauthenticated_access

  def index
  end
end
