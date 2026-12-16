# Suppression physique d'un restaurant et de TOUTES ses données (COM-130) :
# compte gérant et sessions, commandes/tours/lignes/événements, carte (plats,
# groupes d'options, options, catégories), tables, imports de carte et pièces
# jointes ActiveStorage (photos de plats, fichiers d'import).
#
# Utilisée par la purge automatique des essais expirés
# (PurgeExpiredTrialRestaurantsJob) et par la suppression self-service du gérant
# (Admin::AccountsController#destroy). Tout se fait dans une transaction : un
# échec laisse le restaurant intact.
class RestaurantPurge
  def initialize(restaurant)
    @restaurant = restaurant
  end

  def call
    ActiveRecord::Base.transaction do
      purge_attachments
      @restaurant.destroy!
    end
  end

  private
    # Les pièces jointes sont purgées avant la destruction des parentes : Rails
    # supprime les lignes `active_storage_attachments` en cascade mais pas les
    # blobs ni les fichiers stockés.
    def purge_attachments
      @restaurant.menu_items.find_each do |menu_item|
        menu_item.photo.purge if menu_item.photo.attached?
      end
      @restaurant.menu_imports.find_each do |menu_import|
        menu_import.file.purge if menu_import.file.attached?
      end
    end
end
