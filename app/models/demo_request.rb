class DemoRequest < ApplicationRecord
  CONTACT_INVALID_MESSAGE =
    "Ce contact ne semble pas valide. Indiquez un e-mail (ex. contact@monresto.fr) ou un numéro de téléphone."

  # Champ piège anti-robot : jamais persisté (colonne inexistante).
  attr_accessor :site_web

  before_validation :normalize_fields

  validates :restaurant_name, presence: { message: "Indiquez le nom de votre restaurant." },
                              length: { maximum: 120, message: "Le nom du restaurant dépasse 120 caractères." }
  validates :city, presence: { message: "Indiquez votre ville." },
                   length: { maximum: 120, message: "La ville dépasse 120 caractères." }
  validates :contact, presence: { message: "Indiquez un téléphone ou un e-mail pour que l'on vous recontacte." },
                      length: { maximum: 160, message: CONTACT_INVALID_MESSAGE }
  validates :message, length: { maximum: 1000, message: "Votre message dépasse 1000 caractères." }
  validates :consent, acceptance: { message: "Merci de cocher la case pour que nous puissions vous recontacter." }
  validate :contact_must_be_phone_or_email, if: -> { contact.present? && contact.length <= 160 }

  def spam?
    site_web.present?
  end

  private
    def normalize_fields
      self.restaurant_name = restaurant_name.to_s.strip.presence
      self.city = city.to_s.strip.presence
      self.contact = contact.to_s.strip.presence
      self.message = message.to_s.strip.presence
    end

    def contact_must_be_phone_or_email
      value = contact.to_s.strip
      valid = if value.include?("@")
        value.match?(URI::MailTo::EMAIL_REGEXP)
      else
        value.match?(/\A\+?[0-9 ().-]+\z/) && value.gsub(/\D/, "").length.between?(8, 15)
      end

      errors.add(:contact, CONTACT_INVALID_MESSAGE) unless valid
    end
end
