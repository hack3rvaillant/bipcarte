class OptionGroup < ApplicationRecord
  include Reorderable

  belongs_to :menu_item
  has_many :options, -> { order(:position, :id) }, dependent: :destroy, foreign_key: :group_id, inverse_of: :group

  scope :ordered, -> { order(:position, :id) }

  validates :name,
            presence: { message: ->(*) { I18n.t("bipcarte.models.option_group.name_required") } }
  validates :position,
            numericality: { only_integer: true, greater_than_or_equal_to: 0,
                            message: ->(*) { I18n.t("bipcarte.models.option_group.non_negative_integer") } }
  validates :min_sel, :max_sel,
            numericality: { only_integer: true, greater_than_or_equal_to: 0,
                            message: ->(*) { I18n.t("bipcarte.models.option_group.non_negative_integer") } }
  validate :max_sel_at_least_min_sel
  validate :required_group_allows_at_least_one_choice

  # Choix unique : radios quand min_sel == max_sel == 1, cases à cocher sinon
  # (même règle que le JS du panneau, app/javascript/controllers/cart_controller.js).
  def single_choice?
    min_sel == 1 && max_sel == 1
  end

  # Contrainte affichée au client : « 1 choix », « Jusqu'à 3 choix », « De 1 à 2 choix »…
  def constraint_label
    if min_sel == max_sel
      I18n.t("bipcarte.models.option_group.constraints.exact", count: min_sel)
    elsif min_sel.zero?
      I18n.t("bipcarte.models.option_group.constraints.up_to", count: max_sel)
    else
      I18n.t("bipcarte.models.option_group.constraints.range", min: min_sel, max: max_sel)
    end
  end

  private

  def reorder_siblings
    menu_item.option_groups
  end

  def max_sel_at_least_min_sel
    return if min_sel.nil? || max_sel.nil?

    errors.add(:max_sel, I18n.t("bipcarte.models.option_group.max_sel_gte_min_sel")) if max_sel < min_sel
  end

  def required_group_allows_at_least_one_choice
    return unless required?
    return if min_sel.nil? || min_sel >= 1

    errors.add(:min_sel, I18n.t("bipcarte.models.option_group.min_sel_required_group"))
  end
end
