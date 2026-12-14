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

  PHOTO_CONTENT_TYPES = %w[image/jpeg image/png image/webp].freeze
  MAX_PHOTO_BYTES = 5.megabytes

  belongs_to :restaurant
  belongs_to :category
  has_many :option_groups, -> { order(:position, :id) }, dependent: :destroy
  has_many :order_items, dependent: :restrict_with_error
  has_one_attached :photo

  # Saisie du prix en euros par le gérant (« 8,50 » ou « 8.50 » → 850 centimes).
  attr_reader :price_euros_input

  validates :name, presence: { message: "Le nom est obligatoire" }
  validates :price_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 },
                          unless: :price_euros_input_provided?
  validates :station, inclusion: { in: STATIONS, message: "Poste invalide (cuisine ou bar)" }
  validates :kcal, numericality: { only_integer: true, greater_than_or_equal_to: 0,
                                   message: "Les calories doivent être un entier positif ou nul" }, allow_nil: true
  validate :allergens_within_inco
  validate :labels_within_allowed
  validate :price_is_valid
  validate :photo_is_acceptable

  scope :available, -> { where(available: true) }
  scope :ordered, -> { order(:position, :id) }

  def price_euros=(value)
    @price_euros_input = value.to_s.strip
    @price_euros_error = nil

    if @price_euros_input.empty?
      self.price_cents = nil
      @price_euros_error = "Le prix est obligatoire"
    elsif @price_euros_input.match?(/\A-\d+(?:[.,]\d+)?\z/)
      self.price_cents = nil
      @price_euros_error = "Le prix ne peut pas être négatif"
    else
      self.price_cents = self.class.euros_to_cents(@price_euros_input)
      @price_euros_error = "Le prix doit être un montant valide (ex. 8,50)" if price_cents.nil?
    end
  end

  # Réaffiche la saisie brute (ex. « 8,50 ») tant que l'objet n'est pas rechargé.
  def price_euros
    return @price_euros_input if @price_euros_input.present?

    format("%.2f", price_cents / 100.0) if price_cents
  end

  # « 8,50 » / « 8.5 » / « 8 » → centimes entiers ; nil si vide ou invalide.
  def self.euros_to_cents(value)
    saisie = value.to_s.strip
    return nil unless saisie.match?(/\A\d+(?:[.,]\d{1,2})?\z/)

    (BigDecimal(saisie.tr(",", ".")) * 100).round
  end

  # Les cases à cocher envoient une valeur vide (champ caché) : on la retire.
  def labels=(value)
    super(Array(value).map(&:to_s).reject(&:blank?))
  end

  def allergens=(value)
    super(Array(value).map(&:to_s).reject(&:blank?))
  end

  def move_up!
    reorder_within_category(-1)
  end

  def move_down!
    reorder_within_category(1)
  end

  # Prix TTC formaté en français : 850 → « 8,50 € ».
  def price_label
    MoneyFormatting.cents_to_euros(price_cents)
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

  def reorder_within_category(offset)
    ids = category.menu_items.order(:position, :id).pluck(:id)
    index = ids.index(id)
    target = index ? index + offset : -1
    return false if index.nil? || target.negative? || target >= ids.size

    ids[index], ids[target] = ids[target], ids[index]
    transaction do
      ids.each_with_index { |sibling_id, position| MenuItem.where(id: sibling_id).update_all(position: position) }
    end
    true
  end

  # Le setter price_euros= a déjà refusé la saisie (vide, négative, mal formée) :
  # il ne reste qu'à remonter son message. Sinon, numericality valide price_cents.
  def price_is_valid
    errors.add(:price_cents, @price_euros_error) if price_euros_input_provided? && @price_euros_error.present?
  end

  # vrai dès que le setter price_euros= a été appelé (même avec une saisie vide)
  def price_euros_input_provided?
    !@price_euros_input.nil?
  end

  def photo_is_acceptable
    return unless photo.attached?

    if !PHOTO_CONTENT_TYPES.include?(photo.blob.content_type)
      errors.add(:photo, "Format de photo non accepté (jpg, png ou webp)")
    elsif photo.blob.byte_size > MAX_PHOTO_BYTES
      errors.add(:photo, "La photo ne doit pas dépasser 5 Mo")
    end
  end

  def allergens_within_inco
    invalid = Array(allergens) - ALLERGENS
    errors.add(:allergens, "codes INCO inconnus : #{invalid.join(', ')}") if invalid.any?
  end

  def labels_within_allowed
    invalid = Array(labels) - LABELS
    errors.add(:labels, "labels inconnus : #{invalid.join(', ')}") if invalid.any?
  end
end
