module Ui
  # Bandeau d'état partagé (COM-67) : erreur, avertissement, info, succès.
  # S'appuie sur les classes `.bip-banner--*` de components/states.css.
  class BannerComponent < ViewComponent::Base
    TONES = {
      error: "bip-banner bip-banner--error",
      warn: "bip-banner bip-banner--warn",
      info: "bip-banner bip-banner--info",
      success: "bip-banner bip-banner--success"
    }.freeze
    ICONS = { error: "⛔", warn: "⚠", info: "ℹ", success: "✓" }.freeze
    ALERT_TONES = %i[error warn].freeze

    attr_reader :tone, :title, :message, :classes

    def initialize(tone: :info, title: nil, message: nil, classes: nil)
      @tone = TONES.key?(tone.to_sym) ? tone.to_sym : :info
      @title = title
      @message = message
      @classes = classes
    end

    def role
      ALERT_TONES.include?(tone) ? "alert" : "status"
    end

    def css_class
      classes.present? ? "#{TONES.fetch(tone)} #{classes}" : TONES.fetch(tone)
    end

    def icon
      ICONS.fetch(tone)
    end
  end
end
