class OrderRound < ApplicationRecord
  belongs_to :order
  has_many :order_items, dependent: :destroy, foreign_key: :round_id

  validates :round_number, numericality: { only_integer: true, greater_than: 0 },
                           uniqueness: { scope: :order_id }

  before_validation :assign_round_number, on: :create

  private

  def assign_round_number
    return if round_number.present? && round_number > 1

    last = order&.order_rounds&.maximum(:round_number) || 0
    self.round_number = last + 1
  end
end
