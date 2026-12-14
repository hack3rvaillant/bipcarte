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
  RATE_LIMIT_MESSAGE = "Veuillez patienter quelques secondes avant de passer une nouvelle commande."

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

    # Le panier est validé AVANT le rate-limit : un panier invalide doit renvoyer 422
    # (vraie erreur : plat indisponible, option invalide…) et non 429.
    cart = build_cart
    return invalid(cart_error_for(cart)) unless cart.valid?

    create_order(cart)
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
    lines = Payload.new(@items).lines
    Cart.new(lines.map { |line| build_line(line) })
  end

  def build_line(line)
    menu_item = @restaurant.menu_items.find_by(id: line.menu_item_id)
    raise CartError, "Plat introuvable." unless menu_item
    raise CartError, "« #{menu_item.name} » n'est plus disponible." unless menu_item.available

    CartLine.new(
      menu_item: menu_item,
      option_ids: line.option_ids,
      note: line.note,
      quantity: line.qty
    )
  end

  def create_order(cart)
    attempts = 0
    begin
      attempts += 1
      persist_order(cart)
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

  # Transaction unique sérialisée par table : le verrou de ligne (SELECT … FOR UPDATE)
  # empêche deux process concurrents de passer tous deux le check de rate-limit avant
  # le commit de l'autre (check-then-act). L'idempotence est revérifiée sous le verrou.
  def persist_order(cart)
    ActiveRecord::Base.transaction do
      @table.lock!

      existing = @idempotency_key && @table.orders.find_by(idempotency_key: @idempotency_key)
      if existing
        Result.new(order: existing, rejection: :reused)
      elsif rate_limited?
        Result.new(error: RATE_LIMIT_MESSAGE, rejection: :rate_limited)
      else
        Result.new(order: create_records(cart))
      end
    end
  end

  def create_records(cart)
    verify_availability!(cart)
    order = @restaurant.orders.create!(table: @table, status: "received", idempotency_key: @idempotency_key)
    round = order.order_rounds.create!
    cart.lines.each { |line| create_order_item(round, line) }
    order.order_events.create!(from_status: nil, to_status: "received", actor: "client")
    order
  end

  # F28 — revérification de la disponibilité AU MOMENT de l'insertion, sous verrou de
  # ligne du plat (SELECT … FOR UPDATE) : si le gérant passe le plat épuisé pendant
  # l'envoi, la commande est refusée et toute la transaction (Order, OrderRound,
  # OrderItem, OrderEvent) est annulée. Verrouillage par id croissant (pas de deadlock).
  def verify_availability!(cart)
    cart.lines.map(&:menu_item).uniq(&:id).sort_by(&:id).each do |menu_item|
      menu_item.lock!
      raise CartError, "« #{menu_item.name} » n'est plus disponible." unless menu_item.available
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
