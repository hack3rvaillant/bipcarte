require "test_helper"
require "yaml"

# Garde-fous de configuration ops (COM-38) : les variables du canal d'alerte
# doivent être injectées dans les conteneurs Kamal (sinon AlertNotifier est un
# no-op silencieux en prod/staging), et les timeouts SMTP doivent rester courts.
class ObservabilityConfigTest < ActiveSupport::TestCase
  DEPLOY_FILES = %w[config/deploy.yml config/deploy.staging.yml].freeze
  ALERT_SECRETS = %w[
    OPS_ALERT_WEBHOOK_URL OPS_ALERT_EMAIL OPS_ALERT_FROM
    SMTP_ADDRESS SMTP_PORT SMTP_USERNAME SMTP_PASSWORD
  ].freeze

  DEPLOY_FILES.each do |path|
    test "#{path} injecte les variables du canal d'alerte dans env.secret" do
      config = YAML.load_file(Rails.root.join(path))
      secrets = config.dig("env", "secret") || []

      ALERT_SECRETS.each do |key|
        assert_includes secrets, key, "#{path} : #{key} manquante dans env.secret"
      end
    end
  end

  test "production.rb : SMTP avec open_timeout et read_timeout à 5 s" do
    source = File.read(Rails.root.join("config/environments/production.rb"))
    smtp_block = source[/config\.action_mailer\.smtp_settings\s*=\s*\{(.+?)\n    \}/m, 1]

    assert_not_nil smtp_block, "bloc smtp_settings introuvable"
    assert_match(/open_timeout:\s*5\b/, smtp_block)
    assert_match(/read_timeout:\s*5\b/, smtp_block)
  end
end
