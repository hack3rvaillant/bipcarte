# Panier de saisie du personnel (/staff, F26).
#
# Stocké en session (liste de lignes {menu_item_id, qty, option_ids, note}) et
# revalidé intégralement côté serveur via Cart / CartLine : mêmes règles prix,
# options, min/max et note ≤ 140 que la carte client (aucune duplication de logique).
# Le panier ne contient aucun prix : PlaceOrder relit tout en base à l'envoi.
#
# Plafonds (session en cookie chiffré, limite Rails 4 Ko, en-tête Set-Cookie des
# navigateurs ~4 Ko avec le percent-encoding) :
# - MAX_LINES = 10 lignes maximum dans le panier ;
# - MAX_SESSION_BYTES = 1 500 octets de JSON pour les lignes (notes de 140 caractères
#   et options comprises) : marge de sécurité de plus de 500 octets sous la limite.
#   Au-delà, `add` refuse proprement (« Panier plein ») au lieu de laisser le cookie
#   déborder (500 CookieOverflow, panier inutilisable).
# Les entrées dont le plat a été supprimé (orphelines) ne consomment pas de place :
# elles sont purgées à l'ajout suivant.
class StaffCart
  SESSION_KEY = "staff_cart".freeze
  MAX_LINE_QUANTITY = PlaceOrder::Payload::MAX_QUANTITY
  MAX_LINES = 10
  MAX_SESSION_BYTES = 1_500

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

  # Basé sur `lines` (et non les entrées brutes) : un plat supprimé depuis l'ajout
  # rend le panier vide à l'écran, donc le bouton d'envoi doit suivre.
  def empty?
    lines.empty?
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
  # Les entrées orphelines (plat supprimé) sont ignorées, comme dans `lines`.
  def items_payload
    raw_entries.select { |entry| menu_items_by_id.key?(entry["menu_item_id"]) }.map do |entry|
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

    # Les entrées dont le plat a été supprimé ne consomment ni ligne ni octets.
    entries = raw_entries
    existing_ids = menu_items_by_id.keys
    entries = entries.select { |entry| existing_ids.include?(entry["menu_item_id"]) }

    return fail!(I18n.t("bipcarte.models.staff_cart.full_lines", max_lines: MAX_LINES)) if entries.size >= MAX_LINES
    return fail!(I18n.t("bipcarte.models.staff_cart.invalid_note")) if note.to_s.include?("\u0000")

    menu_item = @restaurant.menu_items.find_by(id: menu_item_id)
    return fail!(I18n.t("bipcarte.models.staff_cart.menu_item_not_found")) unless menu_item
    unless menu_item.available
      return fail!(I18n.t("bipcarte.models.staff_cart.menu_item_unavailable", name: menu_item.name))
    end

    unless qty.is_a?(Integer) && qty.between?(1, MAX_LINE_QUANTITY)
      return fail!(I18n.t("bipcarte.models.staff_cart.invalid_quantity", max: MAX_LINE_QUANTITY))
    end

    cart_line = CartLine.new(menu_item: menu_item, option_ids: option_ids, note: note, quantity: qty)
    return fail!(cart_line_error(cart_line)) unless cart_line.valid?

    entries << {
      "menu_item_id" => menu_item.id,
      "qty" => qty,
      "option_ids" => Array(option_ids).map(&:to_i).uniq,
      "note" => note.to_s
    }
    if serialized_size(entries) > MAX_SESSION_BYTES
      return fail!(I18n.t("bipcarte.models.staff_cart.full_size"))
    end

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
    messages.any? ? messages.uniq.join(" ") : I18n.t("bipcarte.models.staff_cart.invalid_line")
  end

  def raw_entries
    Array(@session[SESSION_KEY]).map { |entry| entry.to_h.stringify_keys }
  end

  def serialized_size(entries)
    entries.sum { |entry| entry.to_json.bytesize }
  end

  def write_entries(entries)
    @lines = nil
    if entries.empty?
      @session.delete(SESSION_KEY)
    else
      @session[SESSION_KEY] = entries
    end
  end

  # Recalculé à chaque appel (pas de mémoïsation) : le panier peut être muté par add.
  def menu_items_by_id
    @restaurant.menu_items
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
