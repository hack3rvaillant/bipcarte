class PlaceOrder
  # Validation stricte du panier JSON reçu du client : aucun type n'est coercé.
  # Toute entrée invalide lève CartError (→ 422 côté contrôleur), jamais une 500.
  # Les règles métier (plat/options/min-max/note) restent dans CartLine.
  class Payload
    I18N_SCOPE = "#{PlaceOrder::I18N_SCOPE}.payload"
    # Clé partagée avec PlaceOrder (même message pour un identifiant de plat invalide
    # côté payload et un plat introuvable côté service) : une clé = une chaîne.
    MENU_ITEM_NOT_FOUND_KEY = "#{PlaceOrder::I18N_SCOPE}.menu_item_not_found"

    MAX_QUANTITY = 99

    Line = Struct.new(:menu_item_id, :qty, :option_ids, :note, keyword_init: true)

    def initialize(items)
      @items = items
    end

    def lines
      raise CartError, I18n.t("#{I18N_SCOPE}.cart_empty") unless @items.is_a?(Array) && @items.any?

      @items.map { |raw| parse_line(raw) }
    end

    private

    def parse_line(raw)
      raise CartError, I18n.t("#{I18N_SCOPE}.line_invalid") unless raw.is_a?(Hash)

      attributes = raw.to_h.stringify_keys

      Line.new(
        menu_item_id: parse_menu_item_id(attributes["menu_item_id"]),
        qty: parse_quantity(attributes["qty"]),
        option_ids: parse_option_ids(attributes["option_ids"]),
        note: parse_note(attributes["note"])
      )
    end

    def parse_menu_item_id(value)
      raise CartError, I18n.t(MENU_ITEM_NOT_FOUND_KEY) unless value.is_a?(Integer) && value.positive?

      value
    end

    def parse_quantity(value)
      unless value.is_a?(Integer) && value.between?(1, MAX_QUANTITY)
        raise CartError, I18n.t("#{I18N_SCOPE}.quantity_invalid", max: MAX_QUANTITY)
      end

      value
    end

    def parse_option_ids(value)
      return [] if value.nil?

      unless value.is_a?(Array) && value.all? { |id| id.is_a?(Integer) && id.positive? }
        raise CartError, I18n.t("#{I18N_SCOPE}.options_invalid")
      end

      value.uniq
    end

    def parse_note(value)
      return nil if value.nil?
      # PostgreSQL refuse l'octet NUL dans une colonne text (ArgumentError ⇒ 500) :
      # on le rejette ici en 422 pour tenir le contrat « toute violation ⇒ CartError ».
      raise CartError, I18n.t("#{I18N_SCOPE}.note_invalid") unless value.is_a?(String) && !value.include?("\u0000")

      if value.length > CartLine::MAX_NOTE_LENGTH
        raise CartError, I18n.t("#{I18N_SCOPE}.note_too_long", max: CartLine::MAX_NOTE_LENGTH)
      end

      value
    end
  end
end
