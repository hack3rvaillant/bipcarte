class OptionGroup < ApplicationRecord
  belongs_to :menu_item
  has_many :options, -> { order(:position, :id) }, dependent: :destroy, foreign_key: :group_id

  validates :name, presence: true
  validates :min_sel, :max_sel, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :max_sel_at_least_min_sel

  # Choix unique : radios quand min_sel == max_sel == 1, cases à cocher sinon
  # (même règle que le JS du panneau, app/javascript/controllers/cart_controller.js).
  def single_choice?
    min_sel == 1 && max_sel == 1
  end

  # Contrainte affichée au client : « 1 choix », « Jusqu'à 3 choix », « De 1 à 2 choix »…
  def constraint_label
    if min_sel == max_sel
      "#{min_sel} choix"
    elsif min_sel.zero?
      "Jusqu'à #{max_sel} choix"
    else
      "De #{min_sel} à #{max_sel} choix"
    end
  end

  private

  def max_sel_at_least_min_sel
    return if min_sel.nil? || max_sel.nil?

    errors.add(:max_sel, "doit être supérieur ou égal à min_sel") if max_sel < min_sel
  end
end
