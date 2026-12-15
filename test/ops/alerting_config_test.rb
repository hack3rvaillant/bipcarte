require "test_helper"
require "yaml"
require "open3"

# Garde-fous de configuration de l'alerting technique (COM-42) : jobs récurrents
# planifiés, hooks Kamal de déploiement présents et exécutables, journal fichier
# optionnel pour le parseur 5xx, runbook docs/ops/alerting.md.
class AlertingConfigTest < ActiveSupport::TestCase
  test "config/recurring.yml planifie les jobs d'alerting technique en production" do
    recurring = YAML.load_file(Rails.root.join("config/recurring.yml")).fetch("production")

    assert_equal "RecurringJobFailureAlertJob", recurring.dig("recurring_job_failure_alert", "class")
    assert_equal "Http5xxSpikeAlertJob", recurring.dig("http_5xx_spike_alert", "class")
    assert_equal "DiskSpaceAlertJob", recurring.dig("disk_space_alert", "class")
  end

  test "les hooks Kamal pre-deploy et post-deploy existent, sont exécutables et valides" do
    %w[pre-deploy post-deploy].each do |hook|
      path = Rails.root.join(".kamal/hooks", hook)

      assert File.exist?(path), "hook manquant : #{hook}"
      assert File.executable?(path) || File.stat(path).mode & 0o111 != 0, "hook non exécutable : #{hook}"
      _out, err, status = Open3.capture3("sh", "-n", path.to_s)
      assert status.success?, "sh -n a échoué pour #{hook} : #{err}"
    end
    assert_includes File.read(Rails.root.join(".kamal/hooks/pre-deploy")), "deploy_alert\" start"
    assert_includes File.read(Rails.root.join(".kamal/hooks/post-deploy")), "deploy_alert\" success"
  end

  test "production.rb expose le journal fichier optionnel OPS_RAILS_LOG_TO_FILE pour le parseur 5xx" do
    source = File.read(Rails.root.join("config/environments/production.rb"))

    assert_includes source, "OPS_RAILS_LOG_TO_FILE"
    assert_includes source, "OPS_RAILS_LOG_PATH"
    assert_includes source, "ActiveSupport::BroadcastLogger"
  end

  test "docs/ops/alerting.md documente les alertes, les seuils et les actions board" do
    doc = File.read(Rails.root.join("docs/ops/alerting.md"))

    %w[
      RecurringJobFailureAlertJob Http5xxSpikeAlertJob DiskSpaceAlertJob
      bin/ops/deploy_alert ops:test_alert OPS_DISK_WARN_PERCENT OPS_5XX_ALERT_COUNT
      OPS_DEPLOY_PING_URL OPS_RAILS_LOG_PATH AlertNotifier
    ].each do |needle|
      assert_includes doc, needle, "docs/ops/alerting.md doit mentionner #{needle}"
    end
  end
end
