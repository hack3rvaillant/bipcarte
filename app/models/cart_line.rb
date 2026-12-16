# Ligne de panier côté client — logique de RÉFÉRENCE du panier Bipcarte.
#
# T-08 (envoi de commande, F06) réutilisera cette classe pour le recalcul serveur
# du total : ne jamais faire confiance au panier client. Le JS Stimulus du panneau
# (app/javascript/controllers/cart_controller.js) duplique ces règles pour
# l'affichage uniquement — toute modification ici doit être reportée là-bas.
class CartLine
  include ActiveModel::Model

  # Aligné sur OrderItem (validates :note, length: { maximum: 140 }).
  MAX_NOTE_LENGTH = 140

  attr_reader :menu_item, :quantity, :note, :option_ids, :selected_options

  validate :quantity_is_valid
  validate :note_within_limit
  validate :selected_options_are_known
  validate :option_groups_satisfied

  def initialize(menu_item:, option_ids: [], note: nil, quantity: 1)
    @menu_item = menu_item
    @option_ids = Array(option_ids).map(&:to_i).uniq
    @note = note.to_s
    @quantity = coerce_quantity(quantity)
    @selected_options = all_options.select { |option| @option_ids.include?(option.id) }
  end

  # Prix unitaire TTC : prix du plat + somme des suppléments choisis.
  def unit_price_cents
    menu_item.price_cents + selected_options.sum(&:price_delta_cents)
  end

  # Prix de la ligne : (prix du plat + suppléments) × quantité.
  def total_cents
    unit_price_cents * quantity.to_i
  end

  def total_label
    MoneyFormatting.cents_to_euros(total_cents)
  end

  private

  def coerce_quantity(value)
    Integer(value)
  rescue ArgumentError, TypeError
    nil
  end

  def all_options
    @all_options ||= menu_item.option_groups.flat_map { |group| group.options.to_a }
  end

  def quantity_is_valid
    return if quantity.is_a?(Integer) && quantity.positive?

    errors.add(:quantity, I18n.t("bipcarte.models.cart_line.quantity_invalid"))
  end

  def note_within_limit
    return if note.length <= MAX_NOTE_LENGTH

    errors.add(:note, I18n.t("bipcarte.models.cart_line.note_too_long", max: MAX_NOTE_LENGTH))
  end

  def selected_options_are_known
    return if (option_ids - selected_options.map(&:id)).empty?

    errors.add(:options, I18n.t("bipcarte.models.cart_line.unknown_option"))
  end

  # Règle min/max par groupe (même règle que le JS du panneau) :
  # - groupe obligatoire : au moins [min_sel, 1].max options ;
  # - groupe facultatif : vide accepté ; sinon entre min_sel et max_sel.
  def option_groups_satisfied
    menu_item.option_groups.each do |group|
      count = selected_options.count { |option| option.group_id == group.id }
      minimum = group.required ? [ group.min_sel, 1 ].max : group.min_sel

      if count > group.max_sel
        errors.add(:options,
          I18n.t("bipcarte.models.cart_line.group_max", group: group.name, max: group.max_sel))
      elsif count < minimum
        errors.add(:options,
          I18n.t("bipcarte.models.cart_line.group_min", group: group.name, min: minimum))
      end
    end
  end
end
