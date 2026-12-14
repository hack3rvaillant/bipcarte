# Création transactionnelle d'une commande client (F06) à partir du panier local.
#
# Recalcul intégral côté serveur : les prix unitaires, les options et leurs suppléments
# sont relus en base via MenuItem / CartLine — le panier client n'est jamais cru.
#
# - Idempotence double-tap : Idempotency-Key (UUID généré côté client) stockée dans
#   orders.idempotency_key, index unique (table_id, idempotency_key) WHERE NOT NULL.
#   Un rejeu de la même clé renvoie la commande déjà créée (même numéro de ticket).
# - Rate-limit : 1 commande / 5 s / table, vérifié en base (multi-process, aucun cache
#   partagé requis) ; un rejeu idempotent n'est pas concerné.
class PlaceOrder
  RATE_LIMIT_WINDOW = 5.seconds
  MAX_IDEMPOTENCY_KEY_LENGTH = 128

  class CartError < StandardError; end

  Result = Struct.new(:order, :error, :rejection, keyword_init: true) do
    def success?
      error.nil?
    end

    def rate_limited?
      rejection == :rate_limited
    end

    def reused?
      rejection == :reused
    end
  end

  def initialize(table:, items:, idempotency_key: nil)
    @table = table
    @restaurant = table.restaurant
    @items = items
    @idempotency_key = idempotency_key.to_s.strip.presence
  end

  def call
    return invalid("Clé d'idempotence invalide.") if @idempotency_key&.length.to_i > MAX_IDEMPOTENCY_KEY_LENGTH

    if @idempotency_key
      existing = @table.orders.find_by(idempotency_key: @idempotency_key)
      return Result.new(order: existing, rejection: :reused) if existing
    end

    if rate_limited?
      return Result.new(error: "Veuillez patienter quelques secondes avant de passer une nouvelle commande.",
                        rejection: :rate_limited)
    end

    create_order(build_cart)
  rescue CartError => e
    invalid(e.message)
  end

  private

  def invalid(message)
    Result.new(error: message, rejection: :invalid)
  end

  def rate_limited?
    @table.orders.where("created_at > ?", Time.current - RATE_LIMIT_WINDOW).exists?
  end

  def build_cart
    raise CartError, "Le panier est vide." unless @items.is_a?(Array) && @items.any?

    Cart.new(@items.map { |raw| build_line(raw) })
  end

  def build_line(raw)
    raise CartError, "Ligne de panier invalide." unless raw.is_a?(Hash)

    attributes = raw.to_h.stringify_keys
    menu_item = @restaurant.menu_items.find_by(id: attributes["menu_item_id"])
    raise CartError, "Plat introuvable." unless menu_item
    raise CartError, "« #{menu_item.name} » n'est plus disponible." unless menu_item.available

    CartLine.new(
      menu_item: menu_item,
      option_ids: attributes["option_ids"] || [],
      note: attributes["note"],
      quantity: attributes.fetch("qty", 1)
    )
  end

  def create_order(cart)
    unless cart.valid?
      return invalid(cart_error_for(cart))
    end

    attempts = 0
    begin
      attempts += 1
      Result.new(order: persist_order(cart))
    rescue ActiveRecord::RecordNotUnique
      # Course sur la clé d'idempotence ou sur la séquence journalière des tickets.
      existing = @idempotency_key && @table.orders.find_by(idempotency_key: @idempotency_key)
      return Result.new(order: existing, rejection: :reused) if existing

      retry if attempts < 3
      raise
    end
  end

  def cart_error_for(cart)
    messages = cart.lines.flat_map { |line| line.errors.full_messages }
    messages.any? ? messages.uniq.join(" ") : "Panier invalide."
  end

  def persist_order(cart)
    ActiveRecord::Base.transaction do
      order = @restaurant.orders.create!(table: @table, status: "received", idempotency_key: @idempotency_key)
      round = order.order_rounds.create!
      cart.lines.each { |line| create_order_item(round, line) }
      order.order_events.create!(from_status: nil, to_status: "received", actor: "client")
      order
    end
  end

  def create_order_item(round, line)
    round.order_items.create!(
      menu_item: line.menu_item,
      name_snapshot: line.menu_item.name,
      unit_price_cents: line.unit_price_cents,
      qty: line.quantity,
      note: line.note.presence,
      station: line.menu_item.station,
      options_snapshot: line.selected_options.map do |option|
        {
          "group_name" => option.group.name,
          "name" => option.name,
          "price_delta_cents" => option.price_delta_cents
        }
      end
    )
  end
end
