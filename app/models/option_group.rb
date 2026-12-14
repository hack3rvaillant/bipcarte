class OptionGroup < ApplicationRecord
  belongs_to :menu_item
  has_many :options, -> { order(:position, :id) }, dependent: :destroy, foreign_key: :group_id

  validates :name, presence: true
  validates :min_sel, :max_sel, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :max_sel_at_least_min_sel

  private

  def max_sel_at_least_min_sel
    return if min_sel.nil? || max_sel.nil?

    errors.add(:max_sel, "doit être supérieur ou égal à min_sel") if max_sel < min_sel
  end
end
