require "test_helper"
require "yaml"

# Garde-fous de configuration de l'envoi email via la Hostinger Mail API
# (COM-121) : sélection du delivery method en production (API prioritaire,
# SMTP en secours), injection des variables dans les deux destinations Kamal.
class HostingerMailConfigTest < ActiveSupport::TestCase
  DEPLOY_FILES = %w[config/deploy.yml config/deploy.staging.yml].freeze
  MAILBOX_ID = "ACcd2a971bc3b0d08380c3539869ec".freeze

  DEPLOY_FILES.each do |path|
    test "#{path} déclare HOSTINGER_EMAIL_API_KEY en secret et HOSTINGER_EMAIL_MAILBOX_ID en clear" do
      config = YAML.load_file(Rails.root.join(path))
      secrets = config.dig("env", "secret") || []
      clear = config.dig("env", "clear") || {}

      assert_includes secrets, "HOSTINGER_EMAIL_API_KEY", "#{path} : HOSTINGER_EMAIL_API_KEY manquante dans env.secret"
      assert_equal MAILBOX_ID, clear["HOSTINGER_EMAIL_MAILBOX_ID"],
        "#{path} : HOSTINGER_EMAIL_MAILBOX_ID doit valoir #{MAILBOX_ID}"
    end

    test "#{path} conserve les variables SMTP et funnel démo (compat)" do
      config = YAML.load_file(Rails.root.join(path))
      secrets = config.dig("env", "secret") || []
      clear = config.dig("env", "clear") || {}

      %w[SMTP_ADDRESS SMTP_PORT SMTP_USERNAME SMTP_PASSWORD].each do |key|
        assert_includes secrets, key, "#{path} : #{key} manquante dans env.secret"
      end
      assert_equal "demo@bipcarte.fr", clear["DEMO_MAILER_FROM"]
      assert_equal "demo@bipcarte.fr", clear["DEMO_NOTIFICATION_EMAIL"]
    end
  end

  test "production.rb : Hostinger API prioritaire quand la clé ET la boîte sont présentes" do
    source = production_source
    hostinger_index = source.index("config.action_mailer.delivery_method = :hostinger_mail_api")
    smtp_index = source.index("config.action_mailer.delivery_method = :smtp")

    assert_not_nil hostinger_index, "production.rb doit sélectionner :hostinger_mail_api"
    assert_not_nil smtp_index, "production.rb doit conserver le repli SMTP"
    assert hostinger_index < smtp_index, "Hostinger Mail API doit être testé avant le SMTP"

    hostinger_branch = source[/if ENV\["HOSTINGER_EMAIL_API_KEY"\][^\n]*\n(?:.*\n)*?\s*config\.action_mailer\.delivery_method = :hostinger_mail_api/]
    assert_not_nil hostinger_branch, "branche Hostinger introuvable dans production.rb"
    assert_includes hostinger_branch, 'ENV["HOSTINGER_EMAIL_API_KEY"].present?'
    assert_includes hostinger_branch, 'ENV["HOSTINGER_EMAIL_MAILBOX_ID"].present?'

    smtp_branch = source[/elsif ENV\["SMTP_ADDRESS"\][^\n]*\n(?:.*\n)*?\s*config\.action_mailer\.delivery_method = :smtp/]
    assert_not_nil smtp_branch, "le repli SMTP doit être dans un `elsif ENV[\"SMTP_ADDRESS\"].present?`"
  end

  test "production.rb : le bloc SMTP existant reste inchangé (timeouts 5 s)" do
    source = production_source
    smtp_block = source[/config\.action_mailer\.smtp_settings\s*=\s*\{(.+?)\n    \}/m, 1]

    assert_not_nil smtp_block, "bloc smtp_settings introuvable"
    assert_match(/open_timeout:\s*5\b/, smtp_block)
    assert_match(/read_timeout:\s*5\b/, smtp_block)
  end

  test "production.rb : aucun secret ni clé API en dur" do
    source = production_source
    assert_no_match(/Bearer\s+[A-Za-z0-9._-]{16,}/, source)
    assert_no_match(/HOSTINGER_EMAIL_API_KEY\s*=\s*["'][^"']+["']/, source)
  end

  test "initializer : enregistre le delivery method :hostinger_mail_api auprès d'ActionMailer" do
    initializer = Rails.root.join("config/initializers/hostinger_mail_api.rb")
    assert initializer.exist?, "config/initializers/hostinger_mail_api.rb manquant"
    assert_match(/add_delivery_method\s+:hostinger_mail_api,\s*HostingerMailApiDelivery/, initializer.read)
    assert_equal HostingerMailApiDelivery, ActionMailer::Base.delivery_methods[:hostinger_mail_api]
  end

  private
    def production_source
      File.read(Rails.root.join("config/environments/production.rb"))
    end
end
