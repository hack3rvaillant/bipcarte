class OrderItem < ApplicationRecord
  belongs_to :round, class_name: "OrderRound", foreign_key: :round_id
  belongs_to :menu_item

  validates :name_snapshot, presence: true
  validates :unit_price_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :qty, numericality: { only_integer: true, greater_than: 0 }
  validates :note, length: { maximum: 140 }, allow_nil: true

  def total_cents
    unit_price_cents * qty
  end
end
