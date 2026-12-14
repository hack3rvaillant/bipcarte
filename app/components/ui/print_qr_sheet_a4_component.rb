module Ui
  # Planche QR A4 (F32) — équivalent du partial shared/ui/_print_qr_sheet_a4 (COM-47).
  # SÉCURITÉ : label[:svg] est injecté en HTML brut par conception ; il doit provenir
  # UNIQUEMENT du générateur local (TableQrCode), jamais d'une donnée utilisateur
  # saisie par le restaurateur.
  class PrintQrSheetA4Component < ViewComponent::Base
    attr_reader :labels

    def initialize(labels: [])
      @labels = labels
    end
  end
end
