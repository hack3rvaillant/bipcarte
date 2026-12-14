class Order < ApplicationRecord
  STATUSES = %w[received preparing ready served].freeze

  belongs_to :restaurant
  belongs_to :table
  has_many :order_rounds, dependent: :destroy
  has_many :order_events, -> { order(:created_at, :id) }, dependent: :destroy

  validates :status, inclusion: { in: STATUSES }
  validates :ticket_number, numericality: { only_integer: true, greater_than: 0 }
  validates :ticket_number, uniqueness: { scope: [ :restaurant_id, :ticket_date ] }

  before_validation :assign_ticket_number, on: :create

  scope :for_day, ->(date = Date.current) { where(ticket_date: date) }
  scope :active, -> { where(status: %w[received preparing ready]) }

  def ticket_label
    format("#%03d", ticket_number)
  end

  def transition_to!(new_status, actor: nil)
    from = status
    transaction do
      update!(status: new_status)
      order_events.create!(from_status: from, to_status: new_status, actor: actor)
    end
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
end
