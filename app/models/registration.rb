# Inscription self-service d'un gérant : un écran, un restaurant + un compte
# gérant créés atomiquement (transaction), essai de 14 jours fixé à l'inscription.
class Registration
  include ActiveModel::Model

  TRIAL_PERIOD = 14.days
  PASSWORD_MIN_LENGTH = 8

  attr_accessor :restaurant_name, :password, :password_confirmation
  attr_reader :email_address, :restaurant, :user

  validates :restaurant_name, presence: true
  validates :email_address, presence: true
  validates :password, presence: true
  validates :password, length: { minimum: PASSWORD_MIN_LENGTH }, confirmation: true, allow_blank: true
  validate :password_confirmation_must_be_present
  validate :email_must_be_available

  def email_address=(value)
    @email_address = value.to_s.strip.downcase
  end

  def save
    return false unless valid?

    attempts = 0
    begin
      attempts += 1
      ActiveRecord::Base.transaction do
        @restaurant = Restaurant.create!(name: restaurant_name, trial_ends_at: Time.current + TRIAL_PERIOD)
        @user = User.create!(restaurant: @restaurant, email_address: email_address,
          password: password, password_confirmation: password_confirmation)
      end
      true
    rescue ActiveRecord::RecordNotUnique
      if User.exists?(email_address: email_address)
        errors.add(:email_address, :taken)
        false
      elsif attempts < 3
        retry
      else
        errors.add(:base, I18n.t("bipcarte.registrations.errors.conflict"))
        false
      end
    rescue ActiveRecord::RecordInvalid
      errors.add(:base, I18n.t("bipcarte.registrations.errors.invalid"))
      false
    end
  end

  private
    # Le validateur `confirmation` de Rails est sauté quand `password_confirmation`
    # est nil : sans ce contrôle, un POST sans confirmation créerait le compte.
    def password_confirmation_must_be_present
      return if password_confirmation.present?

      errors.add(:password_confirmation, :blank,
        message: I18n.t("bipcarte.registrations.errors.password_confirmation_blank"))
    end

    def email_must_be_available
      return if email_address.blank?
      return unless User.exists?(email_address: email_address)

      errors.add(:email_address, :taken)
    end
end
