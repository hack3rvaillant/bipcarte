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

  # F15 : allergènes du plat (badges KDS et ticket).
  def allergen_labels
    menu_item ? menu_item.allergen_labels : []
  end

  # Options snapshot normalisées (clés string, quel que soit le format stocké) :
  # { "group_name" => ..., "name" => ..., "price_delta_cents" => ... }.
  def options_snapshot_list
    Array(options_snapshot).filter_map do |option|
      next unless option.is_a?(Hash)

      name = option["name"] || option[:name]
      next if name.blank?

      {
        "group_name" => presence_or_nil(option["group_name"] || option[:group_name]),
        "name" => name.to_s,
        "price_delta_cents" => (option["price_delta_cents"] || option[:price_delta_cents] || 0).to_i
      }
    end
  end

  private

    def presence_or_nil(value)
      value.to_s.strip.presence
    end
end
