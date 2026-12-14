class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
  # Un compte gérant par restaurant (MVP mono-établissement). Optionnel pour
  # ne pas casser les comptes créés avant le rattachement (seed : bipcarte).
  belongs_to :restaurant, optional: true

  normalizes :email_address, with: ->(email) { email.strip.downcase }

  validates :email_address, presence: true, uniqueness: true
  validates :password, length: { minimum: 8 }, allow_nil: true
end
