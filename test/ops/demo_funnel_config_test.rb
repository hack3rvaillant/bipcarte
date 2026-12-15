require "test_helper"
require "yaml"

# Garde-fous de config du funnel démo (COM-113) : les destinations Kamal doivent
# positionner l'expéditeur et la boîte de réception des demandes, sinon
# DemoRequestMailer retombe silencieusement sur no-reply@bipcarte.fr et aucune
# notification n'est envoyée (DEMO_NOTIFICATION_EMAIL vide = no-op).
class DemoFunnelConfigTest < ActiveSupport::TestCase
  DEPLOY_FILES = %w[config/deploy.yml config/deploy.staging.yml].freeze
  DEMO_VARS = %w[DEMO_MAILER_FROM DEMO_NOTIFICATION_EMAIL].freeze

  DEPLOY_FILES.each do |path|
    test "#{path} positionne l'expéditeur et la boîte de réception du funnel démo" do
      config = YAML.load_file(Rails.root.join(path))
      clear = config.dig("env", "clear") || {}

      DEMO_VARS.each do |key|
        assert_equal "demo@bipcarte.fr", clear[key], "#{path} : #{key} doit valoir demo@bipcarte.fr"
      end
    end

    test "#{path} déclare les secrets SMTP nécessaires à l'envoi de l'accusé de réception" do
      config = YAML.load_file(Rails.root.join(path))
      secrets = config.dig("env", "secret") || []

      %w[SMTP_ADDRESS SMTP_PORT SMTP_USERNAME SMTP_PASSWORD].each do |key|
        assert_includes secrets, key, "#{path} : #{key} manquante dans env.secret"
      end
    end
  end
end
