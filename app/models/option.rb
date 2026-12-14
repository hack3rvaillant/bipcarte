class Option < ApplicationRecord
  belongs_to :group, class_name: "OptionGroup", foreign_key: :group_id

  validates :name, presence: true
  validates :price_delta_cents, numericality: { only_integer: true }

  scope :ordered, -> { order(:position, :id) }

  # Supplément affiché au client : « +0,80 € », « -0,50 € », « 0,00 € » (sans signe si nul).
  def price_delta_label
    return MoneyFormatting.cents_to_euros(0) if price_delta_cents.zero?

    sign = price_delta_cents.positive? ? "+" : "-"
    "#{sign}#{MoneyFormatting.cents_to_euros(price_delta_cents.abs)}"
  end
end
