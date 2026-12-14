class MenuItem < ApplicationRecord
  # 14 allergènes INCO (règlement UE 1169/2011)
  ALLERGENS = %w[
    gluten crustaces oeufs poissons arachides soja lait fruits_a_coque
    celeri moutarde sesame sulfites lupin mollusques
  ].freeze

  LABELS = %w[vegan vegetarien sans_gluten halal].freeze
  STATIONS = %w[cuisine bar].freeze

  # Libellés français des 14 allergènes INCO (règlement UE 1169/2011), mapping centralisé.
  ALLERGEN_LABELS = {
    "gluten" => "Gluten",
    "crustaces" => "Crustacés",
    "oeufs" => "Œufs",
    "poissons" => "Poissons",
    "arachides" => "Arachides",
    "soja" => "Soja",
    "lait" => "Lait",
    "fruits_a_coque" => "Fruits à coque",
    "celeri" => "Céleri",
    "moutarde" => "Moutarde",
    "sesame" => "Sésame",
    "sulfites" => "Sulfites",
    "lupin" => "Lupin",
    "mollusques" => "Mollusques"
  }.freeze

  LABEL_NAMES = {
    "vegan" => "Vegan",
    "vegetarien" => "Végétarien",
    "sans_gluten" => "Sans gluten",
    "halal" => "Halal"
  }.freeze

  belongs_to :restaurant
  belongs_to :category
  has_many :option_groups, -> { order(:position, :id) }, dependent: :destroy
  has_many :order_items, dependent: :restrict_with_error

  validates :name, presence: true
  validates :price_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :station, inclusion: { in: STATIONS }
  validates :kcal, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
  validate :allergens_within_inco
  validate :labels_within_allowed

  scope :available, -> { where(available: true) }
  scope :ordered, -> { order(:position, :id) }

  def price_euros
    format("%.2f", price_cents / 100.0)
  end

  # Prix TTC formaté en français : 850 → « 8,50 € ».
  def price_label
    format("%d,%02d €", price_cents / 100, price_cents % 100)
  end

  # Libellés français des allergènes du plat, dans l'ordre renseigné.
  def allergen_labels
    Array(allergens).map { |code| ALLERGEN_LABELS.fetch(code, code) }
  end

  # Libellés français des labels du plat (vegan, végétarien, sans gluten, halal).
  def label_names
    Array(labels).map { |code| LABEL_NAMES.fetch(code, code) }
  end

  private

  def allergens_within_inco
    invalid = Array(allergens) - ALLERGENS
    errors.add(:allergens, "codes INCO inconnus : #{invalid.join(', ')}") if invalid.any?
  end

  def labels_within_allowed
    invalid = Array(labels) - LABELS
    errors.add(:labels, "labels inconnus : #{invalid.join(', ')}") if invalid.any?
  end
end
