# Alerte des jobs Solid Queue en échec (COM-42, runbook : docs/ops/alerting.md).
#
# Récurrent via config/recurring.yml (toutes les 15 min en production) : lit les
# `SolidQueue::FailedExecution` (base `queue` en production), regroupe par classe
# de job et alerte via AlertNotifier :
# - une seule alerte par classe de job et par cooldown
#   (OPS_RECURRING_JOB_COOLDOWN_HOURS, défaut 24 h) ;
# - chaque exécution déjà signalée est marquée traitée dans Rails.cache
#   (Solid Cache, TTL 7 jours) pour ne jamais re-signaler deux fois la même ;
# - AlertNotifier.notify ne lève pas : il retourne false en cas d'échec d'envoi
#   (webhook en erreur, timeout, pas de canal). Dans ce cas l'exécution n'est
#   PAS marquée et le cooldown n'est pas posé : l'alerte est retraitée à la
#   passe suivante ; le job ne lève jamais.
# Aucune PII : seuls la classe du job, le compteur, la tâche récurrente
# éventuelle et la date du dernier échec sont envoyés (jamais le message
# d'erreur ni les arguments du job).
class RecurringJobFailureAlertJob < ApplicationJob
  include Ops::AdvisoryLock
  include Ops::EnvConfig

  queue_as :default

  SOURCE_NAME = "recurring_job_failure"
  LOCK_KEY = 4_205_241_003
  DEFAULT_COOLDOWN_HOURS = 24
  TREATED_TTL = 7.days

  def perform
    with_advisory_lock(LOCK_KEY) { check_failed_executions }
  rescue StandardError => error
    Rails.logger.warn("RecurringJobFailureAlertJob: vérification interrompue (#{error.class.name})")
    nil
  end

  private
    def check_failed_executions
      grouped = failed_executions.group_by { |execution| execution.job.class_name }

      grouped.each do |class_name, executions|
        next if cooldown_active?(class_name)

        pending = executions.reject { |execution| treated?(execution) }
        next if pending.empty?

        alert_class_failures(class_name, pending)
      end
    end

    # Borné aux 30 derniers jours pour ne pas charger indéfiniment de vieux
    # échecs (Solid Queue ne les purge pas par défaut).
    def failed_executions
      SolidQueue::FailedExecution.includes(:job)
        .where("solid_queue_failed_executions.created_at >= ?", 30.days.ago)
        .order(:created_at)
        .to_a
    end

    def alert_class_failures(class_name, pending)
      sent = AlertNotifier.notify(
        title: "Bipcarte — job Solid Queue en échec",
        body: body_for(class_name, pending),
        severity: :critical,
        source: SOURCE_NAME
      )
      return false unless sent

      mark_treated(class_name, pending)
      true
    rescue StandardError => error
      Rails.logger.error("RecurringJobFailureAlertJob: échec de l'alerte (#{error.class.name})")
      false
    end

    def body_for(class_name, pending)
      parts = [ "job=#{class_name}", "échecs=#{pending.size}" ]
      task_keys = SolidQueue::RecurringExecution.where(job_id: pending.map(&:job_id)).distinct.pluck(:task_key).compact
      parts << "tache=#{task_keys.join(',')}" if task_keys.any?
      parts << "dernier=#{pending.last.created_at.utc.iso8601}"
      parts.join(" ")
    end

    def mark_treated(class_name, pending)
      cooldown_hours = integer_env("OPS_RECURRING_JOB_COOLDOWN_HOURS", DEFAULT_COOLDOWN_HOURS)
      Rails.cache.write(cooldown_key(class_name), true, expires_in: cooldown_hours.hours)
      pending.each { |execution| Rails.cache.write(treated_key(execution.id), true, expires_in: TREATED_TTL) }
    end

    def cooldown_active?(class_name)
      Rails.cache.exist?(cooldown_key(class_name))
    end

    def treated?(execution)
      Rails.cache.exist?(treated_key(execution.id))
    end

    def cooldown_key(class_name)
      "ops:recurring_job_failure_alert:cooldown:#{class_name}"
    end

    def treated_key(execution_id)
      "ops:recurring_job_failure_alert:treated:#{execution_id}"
    end
end
