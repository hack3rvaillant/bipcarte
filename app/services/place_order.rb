# Création transactionnelle d'une commande (F06 / F26) à partir d'un panier.
#
# Pipeline PARTAGÉ entre la commande QR du client (`actor: "client"`, défaut) et la
# prise de commande par le staff (`actor: "staff"`, /staff) : même recalcul serveur,
# même statut initial `received`, même compteur journalier `ticket_number`, mêmes
# snapshots (name_snapshot, unit_price_cents, options_snapshot, station, note).
# Seuls l'acteur de l'OrderEvent initial et la règle de rate-limit diffèrent.
#
# Recalcul intégral côté serveur : les prix unitaires, les options et leurs suppléments
# sont relus en base via MenuItem / CartLine — le panier transmis n'est jamais cru.
#
# - Idempotence double-tap : Idempotency-Key (UUID généré côté client / jeton de
#   formulaire staff) stockée dans orders.idempotency_key, index unique
#   (table_id, idempotency_key) WHERE NOT NULL. Un rejeu de la même clé renvoie la
#   commande déjà créée (même numéro de ticket).
# - Rate-limit client (F06) : 1 commande / 5 s / table (seuil/fenêtre :
#   RateLimit::Policies.fetch(:customer_order)), vérifié en base (multi-process,
#   aucun cache partagé requis) ; un rejeu idempotent n'est pas concerné. Seules les
#   commandes d'origine client comptent (une commande staff ne bloque pas le client).
# - Rate-limit staff (F26) : le personnel enchaîne légitimement plusieurs commandes
#   sur la même table (< 5 s) ; on applique donc un plafond de rafale par restaurant
#   (politique :staff_order, 30 commandes staff / minute, décision board du 15/12),
#   suffisant pour le débit normal et bloquant un script.
# - Les refus exposent `retry_after` (RateLimit::RetryAfter) et sont journalisés
#   sans PII via RateLimit::Log (clé hachée). Voir docs/architecture/rate-limiting.md.
class PlaceOrder
  ACTORS = %w[client staff].freeze

  CLIENT_RATE_LIMIT_POLICY = RateLimit::Policies.fetch(:customer_order)
  STAFF_RATE_LIMIT_POLICY = RateLimit::Policies.fetch(:staff_order)

  # Alias historiques : les seuils vivent dans RateLimit::Policies (registre unique).
  RATE_LIMIT_WINDOW = RateLimit::Policies.fetch(:customer_order).within
  MAX_IDEMPOTENCY_KEY_LENGTH = 128

  STAFF_RATE_LIMIT_WINDOW = RateLimit::Policies.fetch(:staff_order).within
  STAFF_RATE_LIMIT_MAX = RateLimit::Policies.fetch(:staff_order).to

  I18N_SCOPE = "bipcarte.place_order.errors"

  class CartError < StandardError; end

  Result = Struct.new(:order, :round, :error, :retry_after, :rejection, keyword_init: true) do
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

  def initialize(table:, items:, idempotency_key: nil, actor: "client", order: nil)
    actor = actor.to_s
    raise ArgumentError, "Acteur inconnu : #{actor.inspect}" unless ACTORS.include?(actor)

    @table = table
    @restaurant = table.restaurant
    @items = items
    @idempotency_key = idempotency_key.to_s.strip.presence
    @actor = actor
    @order = order
  end

  def call
    if @idempotency_key&.length.to_i > MAX_IDEMPOTENCY_KEY_LENGTH
      return invalid(I18n.t("#{I18N_SCOPE}.idempotency_key_invalid"))
    end
    return invalid(I18n.t("#{I18N_SCOPE}.order_not_found")) if @order && @order.table_id != @table.id

    if @idempotency_key
      existing = idempotent_record
      return reused_result(existing) if existing
    end

    return invalid(I18n.t("#{I18N_SCOPE}.table_inactive")) unless @table.active

    # Le panier est validé AVANT le rate-limit : un panier invalide doit renvoyer 422
    # (vraie erreur : plat indisponible, option invalide…) et non 429.
    cart = build_cart
    return invalid(cart_error_for(cart)) unless cart.valid?

    @order ? create_round(cart) : create_order(cart)
  rescue CartError => e
    invalid(e.message)
  end

  private

  def invalid(message)
    Result.new(order: @order, error: message, rejection: :invalid)
  end

  def idempotent_record
    if @order
      @order.order_rounds.find_by(idempotency_key: @idempotency_key)
    else
      @table.orders.find_by(idempotency_key: @idempotency_key)
    end
  end

  def reused_result(record)
    if @order
      Result.new(order: @order, round: record, rejection: :reused)
    else
      Result.new(order: record, rejection: :reused)
    end
  end

  # État des limites en base (étage critique, fail-closed) : renvoie nil si la
  # requête passe, ou { count:, retry_after: } si elle est refusée. Les seuils
  # et fenêtres viennent de RateLimit::Policies.
  def client_rate_limit_state(now = Time.current, policy: CLIENT_RATE_LIMIT_POLICY)
    cutoff = now - policy.within_duration
    staff_orders = OrderEvent.where(actor: "staff", from_status: nil).select(:order_id)
    orders = @table.orders.where("orders.created_at > ?", cutoff)
      .where.not(id: staff_orders)
    # Le 1er tour d'une commande créée par le staff n'entre pas dans le quota client
    # (une commande staff ne bloque pas le client), mais les tours ajoutés ensuite
    # (round_number > 1) comptent tous, quelle que soit l'origine de la commande.
    rounds = OrderRound.joins(:order).where(orders: { table_id: @table.id })
      .where("order_rounds.created_at > ?", cutoff)
      .where("order_rounds.round_number > 1 OR orders.id NOT IN (?)", staff_orders)

    timestamps = orders.pluck(:created_at) + rounds.pluck(:created_at)
    return nil if timestamps.size < policy.to

    latest = timestamps.max
    {
      count: timestamps.size,
      retry_after: RateLimit::RetryAfter.compute(latest + policy.within_duration,
        now: now, within: policy.within)
    }
  end

  def staff_rate_limit_state(now = Time.current, policy: STAFF_RATE_LIMIT_POLICY)
    cutoff = now - policy.within_duration
    scope = OrderEvent.where(actor: "staff", from_status: nil)
      .joins(:order)
      .where(orders: { restaurant_id: @restaurant.id })
      .where("orders.created_at > ?", cutoff)
    timestamps = scope.pluck("orders.created_at")
    return nil if timestamps.size < policy.to

    {
      count: timestamps.size,
      retry_after: RateLimit::RetryAfter.compute(timestamps.min + policy.within_duration,
        now: now, within: policy.within)
    }
  end

  def rate_limit_policy
    @actor == "staff" ? STAFF_RATE_LIMIT_POLICY : CLIENT_RATE_LIMIT_POLICY
  end

  def rate_limit_key
    @actor == "staff" ? @restaurant.id : @table.id
  end

  def rate_limit_message
    key = @actor == "staff" ? "staff_rate_limited" : "rate_limited"
    I18n.t("#{I18N_SCOPE}.#{key}")
  end

  def rate_limit_state
    @actor == "staff" ? staff_rate_limit_state : client_rate_limit_state
  end

  # Refus : journal structuré (clé hachée, sans PII) + Retry-After calculé.
  def rate_limited_result(message:, order: nil, round: nil)
    state = rate_limit_state
    return nil unless state

    RateLimit::Log.rejected(policy: rate_limit_policy, key: rate_limit_key,
      count: state[:count], retry_after: state[:retry_after])
    Result.new(order: order, round: round, error: message, rejection: :rate_limited,
      retry_after: state[:retry_after])
  end

  def build_cart
    lines = Payload.new(@items).lines
    Cart.new(lines.map { |line| build_line(line) })
  end

  def build_line(line)
    menu_item = @restaurant.menu_items.find_by(id: line.menu_item_id)
    raise CartError, I18n.t("#{I18N_SCOPE}.menu_item_not_found") unless menu_item
    raise CartError, unavailable_message(menu_item) unless menu_item.available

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
    messages.any? ? messages.uniq.join(" ") : I18n.t("#{I18N_SCOPE}.cart_invalid")
  end

  # Transaction unique sérialisée : verrou de ligne (SELECT … FOR UPDATE) sur la table
  # pour le client, sur le restaurant pour le staff (sérialise les rafales toutes tables
  # confondues). Le verrou empêche deux process concurrents de passer tous deux le check
  # de rate-limit avant le commit de l'autre (check-then-act). L'idempotence est
  # revérifiée sous le verrou.
  def persist_order(cart)
    ActiveRecord::Base.transaction do
      @restaurant.lock! if @actor == "staff"
      @table.lock!

      existing = @idempotency_key && @table.orders.find_by(idempotency_key: @idempotency_key)
      if existing
        Result.new(order: existing, rejection: :reused)
      elsif (limited = rate_limited_result(message: rate_limit_message))
        limited
      else
        RateLimit::Log.allowed(policy: rate_limit_policy, key: rate_limit_key)
        Result.new(order: create_records(cart))
      end
    end
  end

  def create_records(cart)
    verify_availability!(cart)
    order = @restaurant.orders.create!(table: @table, status: "received", idempotency_key: @idempotency_key)
    round = order.order_rounds.create!
    cart.lines.each { |line| create_order_item(round, line) }
    order.order_events.create!(from_status: nil, to_status: "received", actor: @actor)
    order
  end

  # F28 — revérification de la disponibilité AU MOMENT de l'insertion, sous verrou de
  # ligne du plat (SELECT … FOR UPDATE) : si le gérant passe le plat épuisé pendant
  # l'envoi, la commande est refusée et toute la transaction (Order, OrderRound,
  # OrderItem, OrderEvent) est annulée. Verrouillage par id croissant (pas de deadlock).
  def verify_availability!(cart)
    cart.lines.map(&:menu_item).uniq(&:id).sort_by(&:id).each do |menu_item|
      menu_item.lock!
      raise CartError, unavailable_message(menu_item) unless menu_item.available
    end
  end

  def unavailable_message(menu_item)
    I18n.t("#{I18N_SCOPE}.menu_item_unavailable", name: menu_item.name)
  end

  # F07 : ajoute un tour à une commande existante (même commande, même ticket).
  # Le verrou de table sérialise le quota de rate-limit avec les nouvelles commandes ;
  # le verrou de commande sérialise la numérotation des tours (index unique en filet).
  def create_round(cart)
    attempts = 0
    begin
      attempts += 1
      result = persist_round(cart)
      result.order.broadcast_update_later if result.success? && !result.reused?
      result
    rescue ActiveRecord::RecordNotUnique
      existing = @idempotency_key && @order.order_rounds.find_by(idempotency_key: @idempotency_key)
      return Result.new(order: @order, round: existing, rejection: :reused) if existing

      retry if attempts < 3
      raise
    end
  end

  def persist_round(cart)
    ActiveRecord::Base.transaction do
      @table.lock!
      @order.lock!

      existing = @idempotency_key && @order.order_rounds.find_by(idempotency_key: @idempotency_key)
      if existing
        Result.new(order: @order, round: existing, rejection: :reused)
      elsif @order.status == "served"
        Result.new(order: @order, error: I18n.t("#{I18N_SCOPE}.order_closed"), rejection: :invalid)
      elsif (limited = rate_limited_result(message: I18n.t("#{I18N_SCOPE}.rate_limited"), order: @order))
        # F07 : ce chemin renvoyait historiquement la clé client pour tous les acteurs
        # (y compris staff). On reste strictement iso-comportement (COM-95 : aucun texte
        # visible modifié) plutôt que d'introduire le message staff ici.
        limited
      else
        RateLimit::Log.allowed(policy: rate_limit_policy, key: rate_limit_key)
        Result.new(order: @order, round: create_round_records(cart))
      end
    end
  end

  def create_round_records(cart)
    verify_availability!(cart)
    round = @order.order_rounds.create!(idempotency_key: @idempotency_key)
    cart.lines.each { |line| create_order_item(round, line) }
    @order.reopen_for_new_round!
    round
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
