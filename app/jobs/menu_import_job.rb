# Analyse asynchrone d'un import de carte (F31) via Solid Queue. Les erreurs
# transitoires (timeout, 5xx, 429, réseau) sont retentées un nombre borné de
# fois avec backoff, puis l'import passe `failed` (brouillon vide, saisie
# manuelle) ; les erreurs définitives (clé absente, réponse illisible) aussi.
# Le job met à jour le même MenuImport : un retry ne crée jamais de doublon.
class MenuImportJob < ApplicationJob
  queue_as :default

  MAX_ATTEMPTS = 3

  retry_on MenuImportVision::TransientError,
           attempts: MAX_ATTEMPTS,
           wait: :polynomially_longer do |job, error|
    # Retries épuisés : ne marquer `failed` que si l'import est toujours en cours
    # (un abandon ou une publication pendant l'appel reste prioritaire).
    job.arguments.first&.mark_failed_if_processing!(error)
  end

  discard_on ActiveRecord::RecordNotFound

  def perform(menu_import)
    menu_import.reload
    unless menu_import.pending? || menu_import.processing? || menu_import.failed?
      return
    end

    menu_import.mark_processing!
    menu_import.increment!(:attempts)

    draft = MenuImportVision.new(menu_import).call
    # Si le gérant a abandonné l'import pendant l'appel vision, on ne réécrit pas son statut.
    return unless menu_import.reload.processing?

    menu_import.mark_draft!(draft)
  rescue MenuImportVision::NotConfigured, MenuImportVision::InvalidResponse => error
    log_failure(menu_import, error)
    # Même garde que sur le chemin succès : un abandon pendant l'appel n'est pas écrasé.
    menu_import.mark_failed_if_processing!(error)
  end

  private

    def log_failure(menu_import, error)
      Rails.logger.warn("[MenuImportJob] import=#{menu_import.id} échec #{error.class.name}: #{error.message}")
    end
end
