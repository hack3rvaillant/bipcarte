class OrderEvent < ApplicationRecord
  belongs_to :order

  validates :to_status, inclusion: { in: Order::STATUSES }

  before_validation :set_created_at, on: :create

  private

  def set_created_at
    self.created_at ||= Time.current
  end
end
