class OrderRound < ApplicationRecord
  belongs_to :order
  has_many :order_items, dependent: :destroy, foreign_key: :round_id

  validates :round_number, numericality: { only_integer: true, greater_than: 0 },
                           uniqueness: { scope: :order_id }
  validates :idempotency_key, uniqueness: { scope: :order_id }, allow_nil: true

  before_validation :assign_round_number, on: :create

  # F23 : lignes du tour pour un poste donné (un ticket par poste).
  def items_for_station(station)
    order_items.where(station: station.to_s).order(:id)
  end

  # Postes présents dans ce tour (pour générer un ticket par poste).
  def stations
    order_items.distinct.order(:station).pluck(:station)
  end

  private

  def assign_round_number
    return if round_number.present? && round_number > 1

    last = order&.order_rounds&.maximum(:round_number) || 0
    self.round_number = last + 1
  end
end
