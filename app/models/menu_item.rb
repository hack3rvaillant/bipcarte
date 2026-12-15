class MenuItem < ApplicationRecord
  include Reorderable

  # 14 allergènes INCO (règlement UE 1169/2011)
  ALLERGENS = %w[
    gluten crustaces oeufs poissons arachides soja lait fruits_a_coque
    celeri moutarde sesame sulfites lupin mollusques
  ].freeze

  LABELS = %w[vegan vegetarien sans_gluten halal].freeze
  STATIONS = %w[cuisine bar].freeze

  # Libellés français des 14 allergènes INCO (règlement UE 1169/2011), lus dans
  # config/locales/fr-FR.yml (bipcarte.models.menu_item.allergens.*).
  def self.allergen_labels
    {
      "gluten" => I18n.t("bipcarte.models.menu_item.allergens.gluten"),
      "crustaces" => I18n.t("bipcarte.models.menu_item.allergens.crustaces"),
      "oeufs" => I18n.t("bipcarte.models.menu_item.allergens.oeufs"),
      "poissons" => I18n.t("bipcarte.models.menu_item.allergens.poissons"),
      "arachides" => I18n.t("bipcarte.models.menu_item.allergens.arachides"),
      "soja" => I18n.t("bipcarte.models.menu_item.allergens.soja"),
      "lait" => I18n.t("bipcarte.models.menu_item.allergens.lait"),
      "fruits_a_coque" => I18n.t("bipcarte.models.menu_item.allergens.fruits_a_coque"),
      "celeri" => I18n.t("bipcarte.models.menu_item.allergens.celeri"),
      "moutarde" => I18n.t("bipcarte.models.menu_item.allergens.moutarde"),
      "sesame" => I18n.t("bipcarte.models.menu_item.allergens.sesame"),
      "sulfites" => I18n.t("bipcarte.models.menu_item.allergens.sulfites"),
      "lupin" => I18n.t("bipcarte.models.menu_item.allergens.lupin"),
      "mollusques" => I18n.t("bipcarte.models.menu_item.allergens.mollusques")
    }
  end

  # Libellés français des labels du plat, lus dans fr-FR.yml.
  def self.label_names
    {
      "vegan" => I18n.t("bipcarte.models.menu_item.labels.vegan"),
      "vegetarien" => I18n.t("bipcarte.models.menu_item.labels.vegetarien"),
      "sans_gluten" => I18n.t("bipcarte.models.menu_item.labels.sans_gluten"),
      "halal" => I18n.t("bipcarte.models.menu_item.labels.halal")
    }
  end

  PHOTO_CONTENT_TYPES = %w[image/jpeg image/png image/webp].freeze
  MAX_PHOTO_BYTES = 5.megabytes

  belongs_to :restaurant
  belongs_to :category
  has_many :option_groups, -> { order(:position, :id) }, dependent: :destroy
  has_many :order_items, dependent: :restrict_with_error
  has_one_attached :photo

  # Saisie du prix en euros par le gérant (« 8,50 » ou « 8.50 » → 850 centimes).
  attr_reader :price_euros_input

  validates :name,
            presence: { message: ->(*) { I18n.t("bipcarte.models.menu_item.name_required") } }
  validates :price_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 },
                          unless: :price_euros_input_provided?
  validates :station,
            inclusion: { in: STATIONS,
                         message: ->(*) { I18n.t("bipcarte.models.menu_item.station_invalid") } }
  validates :kcal,
            numericality: { only_integer: true, greater_than_or_equal_to: 0,
                            message: ->(*) { I18n.t("bipcarte.models.menu_item.kcal_invalid") } },
            allow_nil: true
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
      @price_euros_error = I18n.t("bipcarte.models.menu_item.price_required")
    elsif @price_euros_input.match?(/\A-\d+(?:[.,]\d+)?\z/)
      self.price_cents = nil
      @price_euros_error = I18n.t("bipcarte.models.menu_item.price_negative")
    else
      self.price_cents = self.class.euros_to_cents(@price_euros_input)
      @price_euros_error = I18n.t("bipcarte.models.menu_item.price_invalid") if price_cents.nil?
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

  # Prix TTC formaté en français : 850 → « 8,50 € ».
  def price_label
    MoneyFormatting.cents_to_euros(price_cents)
  end

  # Libellés français des allergènes du plat, dans l'ordre renseigné.
  def allergen_labels
    Array(allergens).map { |code| self.class.allergen_labels.fetch(code, code) }
  end

  # Libellés français des labels du plat (vegan, végétarien, sans gluten, halal).
  def label_names
    Array(labels).map { |code| self.class.label_names.fetch(code, code) }
  end

  private

  def reorder_siblings
    category.menu_items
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
      errors.add(:photo, I18n.t("bipcarte.models.menu_item.photo_content_type"))
    elsif photo.blob.byte_size > MAX_PHOTO_BYTES
      errors.add(:photo, I18n.t("bipcarte.models.menu_item.photo_too_large"))
    end
  end

  def allergens_within_inco
    invalid = Array(allergens) - ALLERGENS
    if invalid.any?
      errors.add(:allergens,
        I18n.t("bipcarte.models.menu_item.unknown_allergens", codes: invalid.join(", ")))
    end
  end

  def labels_within_allowed
    invalid = Array(labels) - LABELS
    if invalid.any?
      errors.add(:labels,
        I18n.t("bipcarte.models.menu_item.unknown_labels", codes: invalid.join(", ")))
    end
  end
end
