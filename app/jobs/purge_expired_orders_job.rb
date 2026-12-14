# Purge RGPD (MVP_SPEC §9 : « logs de commandes conservés 30 jours » — ticket COM-41).
# Récurrent quotidiennement (config/recurring.yml, 03:30 en production) via Solid Queue.
#
# Règles :
# - ancienneté seule : `ticket_date < 30.days.ago.to_date`. Le jour J-30 et les 30 jours
#   suivants (31 dates) sont conservés ; la numérotation journalière du jour courant
#   (max ticket_number du jour + 1) n'est donc jamais affectée. Une commande restée
#   active au-delà de 30 jours est purgée aussi (aucune PII structurée dans `orders` :
#   ni nom, ni téléphone, ni email — seule la note libre F05 est supprimée avec la
#   commande ; la suppression est conforme).
# - dépendances supprimées avant les commandes (`order_events`, `order_items` via
#   `order_rounds`, `order_rounds`) dans la même transaction, par lots de BATCH_SIZE.
# - `statement_timeout` borné par lot pour ne pas verrouiller la base pendant le service.
# - verrou consultatif Postgres (`pg_try_advisory_lock`) : une purge concurrente est
#   ignorée sans erreur, le verrou est relâché en `ensure` (pas de fuite).
# - idempotent : une ré-exécution ne supprime rien de plus et ne lève pas.
# - en cas d'échec : alerte via `AlertNotifier` (COM-38) uniquement à la dernière
#   tentative (une seule alerte par panne, pas une par retry), puis re-raise pour que
#   Solid Queue marque l'exécution en échec ; un échec d'AlertNotifier ne masque pas
#   l'erreur.
class PurgeExpiredOrdersJob < ApplicationJob
  queue_as :default

  RETENTION_DAYS = 30
  BATCH_SIZE = 500
  MAX_ATTEMPTS = 3
  STATEMENT_TIMEOUT_MS = 15_000
  # Clé arbitraire mais stable, propre à ce job (pg_try_advisory_lock attend un bigint).
  ADVISORY_LOCK_KEY = 4_105_241_000
  SOURCE_NAME = "purge_expired_orders_job"

  retry_on StandardError, attempts: MAX_ATTEMPTS, wait: :polynomially_longer

  def perform
    cutoff = RETENTION_DAYS.days.ago.to_date
    counts = empty_counts
    ran = with_advisory_lock { purge_expired_orders(cutoff, counts) }
    log_result(cutoff, counts, skipped: !ran)
    counts
  rescue StandardError => error
    notify_failure(error) if final_attempt?
    raise
  end

  private

    # `executions` vaut 1 à la première exécution, MAX_ATTEMPTS à la dernière : on
    # n'alerte qu'une fois la panne définitive (dernière tentative de retry_on). Une
    # invocation hors ActiveJob (rake task, `perform` direct : executions = 0) n'a pas
    # de retry : l'échec est immédiatement définitif, on alerte.
    def final_attempt?
      executions.zero? || executions >= MAX_ATTEMPTS
    end

    def purge_expired_orders(cutoff, counts)
      Order.where("ticket_date < ?", cutoff).in_batches(of: BATCH_SIZE) do |batch|
        Order.transaction do
          set_statement_timeout
          order_ids = batch.pluck(:id)
          merge_counts!(counts, delete_batch(order_ids))
        end
      end
    end

    # Enfants d'abord (FK order_items → order_rounds → orders, order_events → orders),
    # la commande en dernier : aucune ligne orpheline même si un DELETE échoue.
    def delete_batch(order_ids)
      round_ids = OrderRound.where(order_id: order_ids).pluck(:id)
      order_events = OrderEvent.where(order_id: order_ids).delete_all
      order_items = OrderItem.where(round_id: round_ids).delete_all
      order_rounds = OrderRound.where(order_id: order_ids).delete_all
      orders = Order.where(id: order_ids).delete_all
      { orders: orders, order_events: order_events, order_items: order_items, order_rounds: order_rounds }
    end

    def set_statement_timeout
      Order.connection.execute("SET LOCAL statement_timeout = #{STATEMENT_TIMEOUT_MS}")
    end

    # Verrou de session Postgres : il n'est pas libéré par un ROLLBACK, d'où le `ensure`.
    # Retourne true si la purge a eu lieu, false si une autre exécution détenait le verrou.
    def with_advisory_lock
      ActiveRecord::Base.connection_pool.with_connection do |connection|
        if try_advisory_lock(connection)
          begin
            yield
          ensure
            unlock(connection)
          end
          true
        else
          false
        end
      end
    end

    # `uncached` : le résultat de pg_try_advisory_lock ne doit jamais sortir du query cache
    # (un `false` mémoïsé ferait ignorer toutes les purges suivantes de la connexion).
    def try_advisory_lock(connection)
      connection.uncached do
        connection.select_value(
          ActiveRecord::Base.sanitize_sql_array([ "SELECT pg_try_advisory_lock(?)", ADVISORY_LOCK_KEY ])
        )
      end
    end

    def unlock(connection)
      connection.uncached do
        connection.select_value(
          ActiveRecord::Base.sanitize_sql_array([ "SELECT pg_advisory_unlock(?)", ADVISORY_LOCK_KEY ])
        )
      end
    end

    def merge_counts!(counts, batch_counts)
      batch_counts.each { |key, value| counts[key] += value }
    end

    def empty_counts
      { orders: 0, order_events: 0, order_items: 0, order_rounds: 0 }
    end

    # Journalisation sans PII : uniquement des compteurs et la date limite.
    def log_result(cutoff, counts, skipped:)
      if skipped
        Rails.logger.warn("[PurgeExpiredOrdersJob] purge déjà en cours (verrou #{ADVISORY_LOCK_KEY} détenu) : exécution ignorée")
        return
      end

      Rails.logger.info(
        "[PurgeExpiredOrdersJob] cutoff=#{cutoff} orders=#{counts[:orders]} order_events=#{counts[:order_events]} " \
        "order_items=#{counts[:order_items]} order_rounds=#{counts[:order_rounds]}"
      )
    end

    # Contrat d'alerte COM-38 : `AlertNotifier.notify(title:, body:, severity:, source:)`.
    # Seuls la classe d'erreur, le message et des métadonnées techniques non-PII sont envoyés.
    def notify_failure(error)
      alert_notifier.notify(
        title: "Bipcarte — purge RGPD 30 jours en échec",
        body: "job=#{self.class.name} env=#{Rails.env} #{error.class}: #{error.message}",
        severity: :critical,
        source: SOURCE_NAME
      )
    rescue StandardError => notification_error
      Rails.logger.error(
        "[PurgeExpiredOrdersJob] alerte non envoyée (#{notification_error.class}: #{notification_error.message}) — " \
        "erreur d'origine : #{error.class}: #{error.message}"
      )
    end

    # Seam unique vers le canal d'alerte (COM-38).
    def alert_notifier
      AlertNotifier
    end
end
