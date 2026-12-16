# Purge des essais de 14 jours expirés (COM-130, T4 du tunnel self-service).
# Récurrent quotidiennement en production (config/recurring.yml, 03:45) via
# Solid Queue.
#
# Règles :
# - ne cible que les restaurants dont `trial_ends_at < Time.current` (essai
#   échu) ; un restaurant `trial_ends_at: nil` (seed `bipcarte`, pilotes) n'est
#   jamais concerné ;
# - traitement par lots (`find_each`), une transaction par restaurant : un
#   échec est journalisé (sans PII) et n'arrête pas la purge des suivants ;
# - supprime toutes les données du restaurant via RestaurantPurge (users,
#   sessions, carte, tables, commandes, imports, pièces jointes ActiveStorage) ;
# - idempotent : une seconde exécution ne purge rien et ne lève pas ;
# - retourne les compteurs `{ purged:, failed: }`.
class PurgeExpiredTrialRestaurantsJob < ApplicationJob
  queue_as :default

  def perform
    counts = { purged: 0, failed: 0 }
    expired_restaurants.find_each do |restaurant|
      begin
        purge_restaurant(restaurant)
        counts[:purged] += 1
      rescue StandardError => error
        counts[:failed] += 1
        # Journalisation sans PII par construction : seul le nom de classe de
        # l'exception est écrit (jamais `error.message`, dont le contenu est
        # arbitraire et pourrait contenir un email, un nom ou un jeton).
        Rails.logger.error(
          "[PurgeExpiredTrialRestaurantsJob] restaurant_id=#{restaurant.id} error=#{error.class}"
        )
      end
    end

    Rails.logger.info(
      "[PurgeExpiredTrialRestaurantsJob] purged=#{counts[:purged]} failed=#{counts[:failed]}"
    )
    counts
  end

  private
    def expired_restaurants
      Restaurant.where("trial_ends_at IS NOT NULL AND trial_ends_at < ?", Time.current)
    end

    def purge_restaurant(restaurant)
      RestaurantPurge.new(restaurant).call
    end
end
