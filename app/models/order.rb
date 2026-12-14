class Order < ApplicationRecord
  STATUSES = %w[received preparing ready served].freeze
  STATUS_LABELS = {
    "received" => "Reçue",
    "preparing" => "En préparation",
    "ready" => "Prête",
    "served" => "Servie"
  }.freeze

  STATUS_LABELS = {
    "received" => "Reçue",
    "preparing" => "En préparation",
    "ready" => "Prête",
    "served" => "Servie"
  }.freeze

  # F27 : cycle strict côté resto (pas de saut d'étape, pas de retour arrière).
  VALID_TRANSITIONS = {
    "received" => %w[preparing],
    "preparing" => %w[ready],
    "ready" => %w[served],
    "served" => []
  }.freeze

  class InvalidTransition < StandardError; end

  belongs_to :restaurant
  belongs_to :table
  has_many :order_rounds, dependent: :destroy
  has_many :order_events, -> { order(:created_at, :id) }, dependent: :destroy

  validates :status, inclusion: { in: STATUSES }
  validates :ticket_number, numericality: { only_integer: true, greater_than: 0 }
  validates :ticket_number, uniqueness: { scope: [ :restaurant_id, :ticket_date ] }
  validates :idempotency_key, uniqueness: { scope: :table_id }, allow_nil: true

  before_validation :assign_ticket_number, on: :create
  after_create_commit :enqueue_order_broadcast

  scope :for_day, ->(date = Date.current) { where(ticket_date: date) }
  scope :active, -> { where(status: %w[received preparing ready]) }
  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  def ticket_label
    format("#%03d", ticket_number)
  end

  def status_label
    STATUS_LABELS.fetch(status, status)
  end

  def table_label
    table.label.to_s.strip.presence || "À emporter"
  end

  # Transition de statut (F27) : horodatée dans order_events avec l'acteur staff.
  # Le verrou de ligne sérialise deux clics concurrents : le second voit le nouveau
  # statut et refuse la transition (aucun double événement incohérent).
  def transition_to!(new_status, actor: nil)
    new_status = new_status.to_s
    transaction do
      lock!
      from = status
      unless VALID_TRANSITIONS.fetch(from, []).include?(new_status)
        raise InvalidTransition, "Transition invalide : #{from} → #{new_status}."
      end

      update!(status: new_status)
      order_events.create!(from_status: from, to_status: new_status, actor: actor)
    end
    enqueue_order_broadcast
    self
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

    # Le broadcast est un effet de bord : une file saturée ou un échec de diffusion
    # ne doit jamais faire échouer la création ni la transition de statut (committée).
    def enqueue_order_broadcast
      OrderBroadcastJob.perform_later(id)
    rescue StandardError => error
      Rails.logger.error("[OrderBroadcastJob] enqueue failed order=#{id}: #{error.class}: #{error.message}")
    end
end
