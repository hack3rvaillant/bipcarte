# Contrôle quotidien de l'occupation disque (COM-42, runbook :
# docs/ops/alerting.md).
#
# Récurrent via config/recurring.yml (chaque nuit en production) : sonde `/` et,
# si BACKUP_DIR est défini, le volume de sauvegardes (`Ops::DiskUsageProbe` =
# `df -P`). Alerte via AlertNotifier si l'occupation dépasse :
# - OPS_DISK_WARN_PERCENT (défaut 85 %) → severity warning,
# - OPS_DISK_CRITICAL_PERCENT (défaut 95 %) → severity critical.
# Cooldown par montage et par sévérité (OPS_DISK_COOLDOWN_HOURS, défaut 24 h),
# posé seulement si l'alerte est partie (AlertNotifier.notify retourne true).
# Une sonde muette (df en échec) ou un échec d'AlertNotifier ne casse jamais le job.
class DiskSpaceAlertJob < ApplicationJob
  include Ops::AdvisoryLock
  include Ops::EnvConfig

  queue_as :default

  SOURCE_NAME = "disk"
  LOCK_KEY = 4_205_241_002
  DEFAULT_WARN_PERCENT = 85
  DEFAULT_CRITICAL_PERCENT = 95
  DEFAULT_COOLDOWN_HOURS = 24
  DEFAULT_MOUNT = "/"

  class << self
    # Injectable pour les tests : callable retournant un objet répondant à #usage(path).
    attr_accessor :probe_factory
  end

  def perform
    with_advisory_lock(LOCK_KEY) { check_disk_space }
  rescue StandardError => error
    Rails.logger.warn("DiskSpaceAlertJob: vérification interrompue (#{error.class.name})")
    nil
  end

  private
    def check_disk_space
      mounts.each do |mount|
        percent = probe.usage(mount)
        next if percent.nil?

        severity = severity_for(percent)
        next if severity.nil? || cooldown_active?(mount, severity)

        alert(mount, percent, severity)
      end
    end

    def mounts
      list = [ DEFAULT_MOUNT ]
      backup_dir = ENV["BACKUP_DIR"].to_s.strip
      list << backup_dir if backup_dir.present? && !list.include?(backup_dir)
      list
    end

    def severity_for(percent)
      return :critical if percent > integer_env("OPS_DISK_CRITICAL_PERCENT", DEFAULT_CRITICAL_PERCENT)
      return :warning if percent > integer_env("OPS_DISK_WARN_PERCENT", DEFAULT_WARN_PERCENT)

      nil
    end

    def alert(mount, percent, severity)
      warn_percent = integer_env("OPS_DISK_WARN_PERCENT", DEFAULT_WARN_PERCENT)
      critical_percent = integer_env("OPS_DISK_CRITICAL_PERCENT", DEFAULT_CRITICAL_PERCENT)

      sent = AlertNotifier.notify(
        title: "Bipcarte — disque presque plein (#{mount} #{percent} %)",
        body: "montage=#{mount} utilisation=#{percent} % seuils=#{warn_percent}/#{critical_percent} %",
        severity: severity,
        source: SOURCE_NAME
      )
      return false unless sent

      cooldown_hours = integer_env("OPS_DISK_COOLDOWN_HOURS", DEFAULT_COOLDOWN_HOURS)
      Rails.cache.write(cooldown_key(mount, severity), true, expires_in: cooldown_hours.hours)
      true
    rescue StandardError => error
      Rails.logger.error("DiskSpaceAlertJob: échec de l'alerte (#{error.class.name})")
      false
    end

    def cooldown_active?(mount, severity)
      Rails.cache.exist?(cooldown_key(mount, severity))
    end

    def cooldown_key(mount, severity)
      "ops:disk_space_alert:#{severity}:#{mount}"
    end

    def probe
      (self.class.probe_factory || -> { Ops::DiskUsageProbe.new }).call
    end
end
