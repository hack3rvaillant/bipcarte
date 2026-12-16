class DemoRequest < ApplicationRecord
  # Champ piège anti-robot : jamais persisté (colonne inexistante).
  attr_accessor :site_web

  before_validation :normalize_fields

  validates :restaurant_name,
            presence: { message: ->(*) { I18n.t("bipcarte.models.demo_request.restaurant_name_required") } },
            length: { maximum: 120,
                      message: ->(*) { I18n.t("bipcarte.models.demo_request.restaurant_name_too_long") } }
  validates :city,
            presence: { message: ->(*) { I18n.t("bipcarte.models.demo_request.city_required") } },
            length: { maximum: 120,
                      message: ->(*) { I18n.t("bipcarte.models.demo_request.city_too_long") } }
  validates :contact,
            presence: { message: ->(*) { I18n.t("bipcarte.models.demo_request.contact_required") } },
            length: { maximum: 160,
                      message: ->(*) { I18n.t("bipcarte.models.demo_request.contact_invalid") } }
  validates :message,
            length: { maximum: 1000,
                      message: ->(*) { I18n.t("bipcarte.models.demo_request.message_too_long") } }
  validates :consent,
            acceptance: { message: ->(*) { I18n.t("bipcarte.models.demo_request.consent_required") } }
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

      errors.add(:contact, I18n.t("bipcarte.models.demo_request.contact_invalid")) unless valid
    end
end
