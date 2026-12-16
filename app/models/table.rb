class Table < ApplicationRecord
  TOKEN_BYTES = 16 # 128 bits

  belongs_to :restaurant
  has_many :orders, dependent: :restrict_with_error

  validates :label, presence: true, uniqueness: { scope: :restaurant_id }
  validates :token, presence: true, uniqueness: true
  validate :token_immutable, on: :update

  before_validation :generate_token, on: :create

  scope :active, -> { where(active: true) }

  def label_for_customer
    label
  end

  # Chemin stable du QR de la table : /r/:slug/t/:token (F01/F32).
  # Le token n'est jamais régénéré : une étiquette déjà imprimée reste valide.
  def scan_path
    Rails.application.routes.url_helpers.customer_menu_path(slug: restaurant.slug, token: token)
  end

  private

  def generate_token
    self.token ||= SecureRandom.urlsafe_base64(TOKEN_BYTES)
  end

  def token_immutable
    errors.add(:token, I18n.t("bipcarte.models.table.token_immutable")) if token_changed?
  end
end
