require "digest"

# Surveillance de la fraîcheur des sauvegardes PostgreSQL de Bipcarte (COM-40,
# runbook : docs/ops/backup_restore.md).
#
# Récurrent via config/recurring.yml (toutes les heures en production) :
# vérifie dans $BACKUP_DIR/<BACKUP_ENV>/daily/ (défaut production) qu'il existe
# une sauvegarde `*.sql.gz.enc` :
# - présente,
# - vieille de moins de BACKUP_MAX_AGE_HOURS (défaut 24 h),
# - non vide et de taille ≥ BACKUP_MIN_BYTES (défaut 1024),
# - accompagnée d'un fichier .sha256 valide.
# Toute anomalie déclenche une alerte via AlertNotifier (COM-38). Un échec
# d'AlertNotifier ne fait jamais planter le job.
#
# Backpressure : un verrou consultatif PostgreSQL (pg_try_advisory_lock) évite
# que deux exécutions concurrentes n'envoient deux alertes ; la seconde sort
# immédiatement. En dev/test sans BACKUP_DIR configuré, le job est un no-op
# documenté (aucune alerte).
class BackupFreshnessCheckJob < ApplicationJob
  queue_as :default

  LOCK_KEY = 400_400_001
  DEFAULT_ENV = "production"
  DEFAULT_MAX_AGE_HOURS = 24
  DEFAULT_MIN_BYTES = 1024
  CHECKSUM_SUFFIX = ".sha256"

  def perform
    directory = backup_directory
    return if directory.nil?

    # Une seule connexion louée pour le verrou ET la libération
    # (pg_try_advisory_lock est lié à la session qui l'a pris).
    ActiveRecord::Base.with_connection do |connection|
      next unless acquire_lock(connection)

      begin
        check_backups(directory)
      ensure
        release_lock(connection)
      end
    end
  end

  private
    def backup_directory
      base = ENV["BACKUP_DIR"].to_s.strip
      if base.empty?
        Rails.logger.info("BackupFreshnessCheckJob: BACKUP_DIR non configuré, vérification ignorée (no-op)")
        return nil
      end

      env_name = ENV["BACKUP_ENV"].to_s.strip
      env_name = DEFAULT_ENV if env_name.empty?
      unless env_name.match?(/\A[a-z0-9_]+\z/)
        raise ArgumentError, "BACKUP_ENV invalide"
      end

      Pathname.new(base).join(env_name, "daily")
    end

    def check_backups(directory)
      unless directory.directory?
        return alert("Répertoire de sauvegarde introuvable", "Répertoire absent : #{directory}")
      end

      backups = backup_files(directory)
      if backups.empty?
        return alert("Sauvegarde PostgreSQL manquante", "Aucune sauvegarde dans #{directory}")
      end

      latest = backups.max_by { |path| File.mtime(path) }
      age_hours = (Time.current - File.mtime(latest)) / 3600.0
      size = File.size(latest)
      basename = File.basename(latest)

      if age_hours > max_age_hours
        return alert(
          "Sauvegarde PostgreSQL trop ancienne",
          format("Dernière sauvegarde %s : %.1f h (> %d h) dans %s", basename, age_hours, max_age_hours, directory)
        )
      end

      if size < min_bytes
        return alert(
          "Sauvegarde PostgreSQL de taille anormale",
          "Dernière sauvegarde #{basename} : #{size} octets (< #{min_bytes}) dans #{directory}"
        )
      end

      unless valid_checksum?(latest)
        return alert(
          "Sauvegarde PostgreSQL : checksum invalide",
          "Checksum absent ou incorrect pour #{basename} dans #{directory}"
        )
      end

      Rails.logger.info(
        format("BackupFreshnessCheckJob: sauvegarde OK (%s, %.1f h, %d octets)", basename, age_hours, size)
      )
      nil
    end

    def backup_files(directory)
      Dir.glob(directory.join("*.sql.gz.enc").to_s).select { |path| File.file?(path) }
    end

    def valid_checksum?(backup_path)
      checksum_path = "#{backup_path}#{CHECKSUM_SUFFIX}"
      return false unless File.file?(checksum_path)

      expected = File.read(checksum_path).split.first.to_s.downcase
      return false if expected.empty?

      expected == Digest::SHA256.file(backup_path).hexdigest
    end

    def max_age_hours
      value = positive_integer_env("BACKUP_MAX_AGE_HOURS", DEFAULT_MAX_AGE_HOURS)
      value
    end

    def min_bytes
      positive_integer_env("BACKUP_MIN_BYTES", DEFAULT_MIN_BYTES)
    end

    def positive_integer_env(name, default)
      raw = ENV[name].to_s.strip
      return default if raw.empty?

      parsed = Integer(raw, exception: false)
      parsed && parsed.positive? ? parsed : default
    end

    def alert(title, body)
      AlertNotifier.notify(title: title, body: body, severity: :critical, source: "backup")
      nil
    rescue StandardError => error
      Rails.logger.error("BackupFreshnessCheckJob: échec de l'alerte (#{error.class.name})")
      nil
    end

    def acquire_lock(connection)
      locked = ActiveModel::Type::Boolean.new.cast(connection.select_value("SELECT pg_try_advisory_lock(#{LOCK_KEY})"))
      unless locked
        Rails.logger.info("BackupFreshnessCheckJob: verrou déjà détenu, vérification ignorée")
      end
      locked
    end

    def release_lock(connection)
      connection.select_value("SELECT pg_advisory_unlock(#{LOCK_KEY})")
    rescue StandardError => error
      Rails.logger.warn("BackupFreshnessCheckJob: échec de libération du verrou (#{error.class.name})")
    end
end
