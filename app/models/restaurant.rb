class Restaurant < ApplicationRecord
  # Ordre de suppression important : les commandes d'abord (elles référencent tables
  # et plats en restrict_with_error), puis les plats, catégories et tables.
  has_many :orders, dependent: :destroy
  has_many :menu_items, dependent: :destroy
  has_many :tables, dependent: :destroy
  has_many :categories, -> { order(:position) }, dependent: :destroy
  has_many :menu_imports, dependent: :destroy

  validates :name, presence: true
  validates :slug, presence: true, uniqueness: true, format: { with: /\A[a-z0-9-]+\z/ }

  def to_param
    slug
  end
end
