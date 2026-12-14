class Restaurant < ApplicationRecord
  has_many :tables, dependent: :destroy
  has_many :categories, -> { order(:position) }, dependent: :destroy
  has_many :menu_items, dependent: :destroy
  has_many :orders, dependent: :destroy

  validates :name, presence: true
  validates :slug, presence: true, uniqueness: true, format: { with: /\A[a-z0-9-]+\z/ }

  def to_param
    slug
  end
end
