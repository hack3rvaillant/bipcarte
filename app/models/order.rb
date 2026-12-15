class Order < ApplicationRecord
  include AASM

  STATUSES = %w[received preparing ready served].freeze

  # F27 : un événement AASM par étape, chaîne stricte (pas de saut, pas de retour arrière).
  TRANSITION_EVENTS = {
    "preparing" => :start_preparing,
    "ready" => :mark_ready,
    "served" => :serve
  }.freeze

  class InvalidTransition < StandardError; end

  belongs_to :restaurant
  belongs_to :table
  has_many :order_rounds, dependent: :destroy
  has_many :order_events, -> { order(:created_at, :id) }, dependent: :destroy

  # State machine des statuts de commande (COM-85) : persistance sur la colonne
  # string `status` existante. `requires_lock` verrouille la ligne (SELECT ... FOR
  # UPDATE) dans la transaction AASM : deux clics concurrents sont sérialisés et le
  # second voit le statut déjà avancé, donc échoue proprement.
  aasm column: :status, whiny_transitions: true, whiny_persistence: true, requires_lock: true do
    state :received, initial: true
    state :preparing
    state :ready
    state :served

    event :start_preparing do
      transitions from: :received, to: :preparing
    end

    event :mark_ready do
      transitions from: :preparing, to: :ready
    end

    event :serve do
      transitions from: :ready, to: :served
    end

    after_all_transitions :record_order_event
  end

  # Seule porte d'entrée publique pour changer de statut : transition_to!
  # garantit le verrou de ligne, l'acteur, l'OrderEvent et le broadcast. Les
  # événements générés par AASM restent disponibles en interne (aasm.fire!).
  private :start_preparing, :start_preparing!, :start_preparing_without_validation!,
          :mark_ready, :mark_ready!, :mark_ready_without_validation!,
          :serve, :serve!, :serve_without_validation!

  validates :status, inclusion: { in: STATUSES }
  validates :ticket_number, numericality: { only_integer: true, greater_than: 0 }
  validates :ticket_number, uniqueness: { scope: [ :restaurant_id, :ticket_date ] }
  validates :idempotency_key, uniqueness: { scope: :table_id }, allow_nil: true

  before_validation :assign_ticket_number, on: :create
  after_create_commit :broadcast_update_later

  scope :for_day, ->(date = Date.current) { where(ticket_date: date) }
  scope :active, -> { where(status: %w[received preparing ready]) }
  # Écran /display (F19) : numéros prêts du jour, du plus récent au plus ancien.
  scope :ready_for_display, ->(date = Date.current) { for_day(date).where(status: "ready").order(ticket_number: :desc) }
  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  def ticket_label
    format("#%03d", ticket_number)
  end

  def status_label
    I18n.t("bipcarte.orders.statuses.#{status}", default: status)
  end

  def table_label
    table.label.to_s.strip.presence || I18n.t("bipcarte.orders.takeaway")
  end

  # Transition de statut (F27) : point d'entrée unique, horodatée dans
  # order_events avec l'acteur staff. La transition est jouée par AASM (verrou
  # de ligne + persistance + événement dans la même transaction), puis le
  # broadcast est enfilé après le commit.
  def transition_to!(new_status, actor: nil)
    new_status = new_status.to_s
    event = TRANSITION_EVENTS.fetch(new_status) do
      raise InvalidTransition,
        I18n.t("bipcarte.models.order.errors.invalid_transition", from: status, to: new_status)
    end

    aasm.fire!(event, actor: actor)
    enqueue_order_broadcast
    self
  rescue AASM::InvalidTransition
    raise InvalidTransition,
      I18n.t("bipcarte.models.order.errors.invalid_transition", from: status, to: new_status)
  end

  # F07 : un nouveau tour arrive sur la commande. Au MVP, le statut de la commande
  # suit le tour actif : une commande déjà En préparation ou Prête repasse Reçue
  # (événement horodaté, acteur client) pour que la cuisine traite le nouveau tour.
  # Une commande servie est close et refuse tout nouveau tour.
  def reopen_for_new_round!
    transaction do
      lock!
      return self if status == "received"
      raise InvalidTransition, I18n.t("bipcarte.models.order.errors.closed") if status == "served"

      from = status
      update!(status: "received")
      order_events.create!(from_status: from, to_status: "received", actor: "client")
    end
    self
  end

  # Le broadcast est un effet de bord : une file saturée ou un échec de diffusion
  # ne doit jamais faire échouer la création, la transition ou l'ajout de tour.
  def broadcast_update_later
    enqueue_order_broadcast
  end

  # Transaction interne : séquence journalière par restaurant.
  # L'index unique (restaurant_id, ticket_date, ticket_number) protège des courses.
  def assign_ticket_number
    self.ticket_date ||= Date.current
    return if ticket_number.present?

    last = self.class.where(restaurant_id: restaurant_id, ticket_date: ticket_date)
      .maximum(:ticket_number) || 0
    self.ticket_number = last + 1
  end

  private

    # Callback AASM : journalise la transition dans order_events, dans la même
    # transaction que le changement de statut (rollback si l'écriture échoue).
    def record_order_event(actor: nil)
      order_events.create!(
        from_status: aasm.from_state.to_s,
        to_status: aasm.to_state.to_s,
        actor: actor
      )
    end

    # Le broadcast est un effet de bord : une file saturée ou un échec de diffusion
    # ne doit jamais faire échouer la création ni la transition de statut (committée).
    def enqueue_order_broadcast
      OrderBroadcastJob.perform_later(id)
    rescue StandardError => error
      Rails.logger.error("[OrderBroadcastJob] enqueue failed order=#{id}: #{error.class}: #{error.message}")
    end
end
