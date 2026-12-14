class PlaceOrder
  # Validation stricte du panier JSON reçu du client : aucun type n'est coercé.
  # Toute entrée invalide lève CartError (→ 422 côté contrôleur), jamais une 500.
  # Les règles métier (plat/options/min-max/note) restent dans CartLine.
  class Payload
    MAX_QUANTITY = 99

    Line = Struct.new(:menu_item_id, :qty, :option_ids, :note, keyword_init: true)

    def initialize(items)
      @items = items
    end

    def lines
      raise CartError, "Le panier est vide." unless @items.is_a?(Array) && @items.any?

      @items.map { |raw| parse_line(raw) }
    end

    private

    def parse_line(raw)
      raise CartError, "Ligne de panier invalide." unless raw.is_a?(Hash)

      attributes = raw.to_h.stringify_keys

      Line.new(
        menu_item_id: parse_menu_item_id(attributes["menu_item_id"]),
        qty: parse_quantity(attributes["qty"]),
        option_ids: parse_option_ids(attributes["option_ids"]),
        note: parse_note(attributes["note"])
      )
    end

    def parse_menu_item_id(value)
      raise CartError, "Plat introuvable." unless value.is_a?(Integer) && value.positive?

      value
    end

    def parse_quantity(value)
      unless value.is_a?(Integer) && value.between?(1, MAX_QUANTITY)
        raise CartError, "Quantité invalide (entier entre 1 et #{MAX_QUANTITY} attendu)."
      end

      value
    end

    def parse_option_ids(value)
      return [] if value.nil?

      unless value.is_a?(Array) && value.all? { |id| id.is_a?(Integer) && id.positive? }
        raise CartError, "Options invalides."
      end

      value.uniq
    end

    def parse_note(value)
      return nil if value.nil?
      # PostgreSQL refuse l'octet NUL dans une colonne text (ArgumentError ⇒ 500) :
      # on le rejette ici en 422 pour tenir le contrat « toute violation ⇒ CartError ».
      raise CartError, "Note invalide." unless value.is_a?(String) && !value.include?("\u0000")

      if value.length > CartLine::MAX_NOTE_LENGTH
        raise CartError, "La note est trop longue (#{CartLine::MAX_NOTE_LENGTH} caractères maximum)."
      end

      value
    end
  end
end
