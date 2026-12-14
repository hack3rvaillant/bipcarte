# Panier de saisie du personnel (/staff, F26).
#
# Stocké en session (liste de lignes {menu_item_id, qty, option_ids, note}) et
# revalidé intégralement côté serveur via Cart / CartLine : mêmes règles prix,
# options, min/max et note ≤ 140 que la carte client (aucune duplication de logique).
# Le panier ne contient aucun prix : PlaceOrder relit tout en base à l'envoi.
class StaffCart
  SESSION_KEY = "staff_cart".freeze
  MAX_LINE_QUANTITY = PlaceOrder::Payload::MAX_QUANTITY

  # Ligne du panier prête à afficher : index de session + CartLine revalidée.
  Line = Struct.new(:index, :cart_line, keyword_init: true) do
    def total_label
      cart_line.total_label
    end
  end

  attr_reader :restaurant, :error

  def initialize(restaurant, session)
    @restaurant = restaurant
    @session = session
  end

  def empty?
    raw_entries.empty?
  end

  def lines
    @lines ||= raw_entries.each_with_index.filter_map do |entry, index|
      menu_item = menu_items_by_id[entry["menu_item_id"]]
      next unless menu_item

      Line.new(
        index: index,
        cart_line: CartLine.new(
          menu_item: menu_item,
          option_ids: Array(entry["option_ids"]),
          note: entry["note"],
          quantity: entry["qty"]
        )
      )
    end
  end

  def cart
    Cart.new(lines.map(&:cart_line))
  end

  def total_cents
    cart.total_cents
  end

  def total_label
    cart.total_label
  end

  # Charge transmise à PlaceOrder : types stricts (entiers), jamais de prix.
  def items_payload
    raw_entries.map do |entry|
      {
        "menu_item_id" => entry["menu_item_id"],
        "qty" => entry["qty"],
        "option_ids" => Array(entry["option_ids"]),
        "note" => entry["note"].presence
      }
    end
  end

  # Ajoute une ligne après validation Cart/CartLine. Retourne true/false et renseigne `error`.
  def add(menu_item_id:, qty: 1, option_ids: [], note: nil)
    @lines = nil
    @error = nil

    menu_item = @restaurant.menu_items.find_by(id: menu_item_id)
    return fail!("Plat introuvable.") unless menu_item
    return fail!("« #{menu_item.name} » n'est plus disponible.") unless menu_item.available

    unless qty.is_a?(Integer) && qty.between?(1, MAX_LINE_QUANTITY)
      return fail!("Quantité invalide (entier entre 1 et #{MAX_LINE_QUANTITY} attendu).")
    end

    cart_line = CartLine.new(menu_item: menu_item, option_ids: option_ids, note: note, quantity: qty)
    return fail!(cart_line_error(cart_line)) unless cart_line.valid?

    entries = raw_entries
    entries << {
      "menu_item_id" => menu_item.id,
      "qty" => qty,
      "option_ids" => Array(option_ids).map(&:to_i).uniq,
      "note" => note.to_s
    }
    write_entries(entries)
    true
  end

  def increment(index)
    update_quantity(index) { |quantity| quantity < MAX_LINE_QUANTITY ? quantity + 1 : nil }
  end

  def decrement(index)
    update_quantity(index) do |quantity|
      quantity > 1 ? quantity - 1 : :remove
    end
  end

  def remove(index)
    entries = raw_entries
    return false unless valid_index?(index, entries)

    entries.delete_at(index)
    write_entries(entries)
    true
  end

  def clear!
    @lines = nil
    write_entries([])
  end

  private

  def fail!(message)
    @error = message
    false
  end

  def cart_line_error(cart_line)
    messages = cart_line.errors.full_messages
    messages.any? ? messages.uniq.join(" ") : "Ligne de panier invalide."
  end

  def raw_entries
    Array(@session[SESSION_KEY]).map { |entry| entry.to_h.stringify_keys }
  end

  def write_entries(entries)
    @lines = nil
    if entries.empty?
      @session.delete(SESSION_KEY)
    else
      @session[SESSION_KEY] = entries
    end
  end

  def menu_items_by_id
    @menu_items_by_id ||= @restaurant.menu_items
      .where(id: raw_entries.map { |entry| entry["menu_item_id"] })
      .index_by(&:id)
  end

  def valid_index?(index, entries)
    index.is_a?(Integer) && index >= 0 && index < entries.size
  end

  def update_quantity(index)
    entries = raw_entries
    return false unless valid_index?(index, entries)

    new_quantity = yield Integer(entries[index]["qty"])
    if new_quantity == :remove
      entries.delete_at(index)
    elsif new_quantity
      entries[index] = entries[index].merge("qty" => new_quantity)
    else
      return false
    end

    write_entries(entries)
    true
  end
end
