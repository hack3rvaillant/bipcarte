module Admin
  # Carte « table » de la page Tester (T3 / COM-131) : un QR scannable par table
  # et le lien direct vers sa carte client.
  # SÉCURITÉ : qr_svg est injecté en HTML brut par conception ; il provient
  # UNIQUEMENT du générateur local TableQrCode#svg (jamais d'une donnée saisie
  # par le restaurateur ni d'une entrée utilisateur).
  class TesterTableCardComponent < ViewComponent::Base
    attr_reader :table, :qr_svg, :menu_path

    def initialize(table:, qr_svg:, menu_path:)
      @table = table
      @qr_svg = qr_svg
      @menu_path = menu_path
    end
  end
end
