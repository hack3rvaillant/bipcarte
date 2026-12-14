class Table < ApplicationRecord
  TOKEN_BYTES = 16 # 128 bits

  belongs_to :restaurant
  has_many :orders, dependent: :restrict_with_error

  validates :label, presence: true, uniqueness: { scope: :restaurant_id }
  validates :token, presence: true, uniqueness: true

  before_validation :generate_token, on: :create

  scope :active, -> { where(active: true) }

  def label_for_customer
    label
  end

  private

  def generate_token
    self.token ||= SecureRandom.urlsafe_base64(TOKEN_BYTES)
  end
end
