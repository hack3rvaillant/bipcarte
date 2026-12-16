class Option < ApplicationRecord
  include Reorderable

  belongs_to :group, class_name: "OptionGroup", foreign_key: :group_id

  validates :name,
            presence: { message: ->(*) { I18n.t("bipcarte.models.option.name_required") } }
  validates :price_delta_cents,
            numericality: { only_integer: true, greater_than_or_equal_to: 0,
                            message: ->(*) { I18n.t("bipcarte.models.option.price_delta") } }
  validates :position,
            numericality: { only_integer: true, greater_than_or_equal_to: 0,
                            message: ->(*) { I18n.t("bipcarte.models.option.non_negative_integer") } }

  scope :ordered, -> { order(:position, :id) }

  # Supplément affiché au client : « +0,80 € », « -0,50 € », « 0,00 € » (sans signe si nul).
  def price_delta_label
    return MoneyFormatting.cents_to_euros(0) if price_delta_cents.zero?

    sign = price_delta_cents.positive? ? "+" : "-"
    "#{sign}#{MoneyFormatting.cents_to_euros(price_delta_cents.abs)}"
  end

  # Supplément saisi en euros dans les formulaires admin (ex. « 0,80 » ou « 1.00 »).
  def price_delta_euros
    format("%.2f", price_delta_cents.to_i / 100.0)
  end

  def price_delta_euros=(value)
    self.price_delta_cents = self.class.euros_to_cents(value)
  end

  # « 0,80 » ⇒ 80, « 1,00 » ⇒ 100, « 1.5 » ⇒ 150 ; nil / non numérique ⇒ nil (invalide).
  def self.euros_to_cents(value)
    return nil if value.nil?

    text = value.to_s.strip.tr(",", ".")
    return nil unless text.match?(/\A-?\d+(?:\.\d{1,2})?\z/)

    (BigDecimal(text) * 100).round.to_i
  end

  private

  def reorder_siblings
    group.options
  end
end
