require "test_helper"
require "fugit"

# COM-130 (T4) — purge automatique des restaurants en essai expiré (14 jours)
# et de toutes leurs données. Planifiée dans config/recurring.yml (production).
class PurgeExpiredTrialRestaurantsJobTest < ActiveJob::TestCase
  class FailingRestaurantPurgeJob < PurgeExpiredTrialRestaurantsJob
    # Message d'erreur volontairement porteur de PII : il ne doit jamais
    # apparaître dans les logs (seule la classe de l'exception est journalisée).
    PII_ERROR_MESSAGE = "échec pour Premier Secret (premier-purge@example.com, patron@example.com)".freeze

    class << self
      attr_accessor :failing_restaurant_id
    end

    private

      def purge_restaurant(restaurant)
        raise RuntimeError, PII_ERROR_MESSAGE if restaurant.id == self.class.failing_restaurant_id
        super
      end
  end

  setup do
    FailingRestaurantPurgeJob.failing_restaurant_id = nil
  end

  teardown do
    FailingRestaurantPurgeJob.failing_restaurant_id = nil
  end

  # Construit un restaurant avec toutes les dépendances du périmètre :
  # user + session, catégorie, plat + photo, groupe d'options + option, table,
  # commande + tour + ligne + événement, import + fichier.
  def build_restaurant_with_all_data(name:, slug:, trial_ends_at:)
    restaurant = Restaurant.create!(name: name, slug: slug, trial_ends_at: trial_ends_at)
    user = User.create!(restaurant: restaurant, email_address: "#{slug}@example.com",
      password: "password123")
    session = user.sessions.create!
    category = restaurant.categories.create!(name: "Kebabs", position: 0)
    item = restaurant.menu_items.create!(category: category, name: "Kebab", price_cents: 850,
      station: "cuisine")
    item.photo.attach(
      io: File.open(Rails.root.join("test/fixtures/files/plat.jpg")),
      filename: "plat.jpg", content_type: "image/jpeg"
    )
    group = item.option_groups.create!(name: "Sauce", required: false, min_sel: 0, max_sel: 1)
    option = group.options.create!(name: "Blanche", price_delta_cents: 0)
    table = restaurant.tables.create!(label: "Table 1")
    order = restaurant.orders.create!(table: table)
    event = order.order_events.create!(to_status: "received")
    round = order.order_rounds.create!
    order_item = round.order_items.create!(menu_item: item, name_snapshot: "Kebab",
      unit_price_cents: 850, qty: 1, station: "cuisine")
    menu_import = restaurant.menu_imports.create!(status: "draft", draft: {})
    menu_import.file.attach(
      io: File.open(Rails.root.join("test/fixtures/files/plat.pdf")),
      filename: "carte.pdf", content_type: "application/pdf"
    )
    photo_key = item.photo.blob.key
    import_key = menu_import.file.blob.key

    {
      restaurant: restaurant, user: user, session: session, category: category,
      item: item, photo_blob_id: item.photo.blob.id, group: group, option: option,
      table: table, order: order, event: event, round: round, order_item: order_item,
      menu_import: menu_import, import_blob_id: menu_import.file.blob.id,
      photo_file_path: ActiveStorage::Blob.service.path_for(photo_key),
      import_file_path: ActiveStorage::Blob.service.path_for(import_key)
    }
  end

  def assert_all_data_gone(data)
    assert_not Restaurant.exists?(data[:restaurant].id)
    assert_not User.exists?(data[:user].id)
    assert_not Session.exists?(data[:session].id)
    assert_not Category.exists?(data[:category].id)
    assert_not MenuItem.exists?(data[:item].id)
    assert_not OptionGroup.exists?(data[:group].id)
    assert_not Option.exists?(data[:option].id)
    assert_not Table.exists?(data[:table].id)
    assert_not Order.exists?(data[:order].id)
    assert_not OrderRound.exists?(data[:round].id)
    assert_not OrderItem.exists?(data[:order_item].id)
    assert_not OrderEvent.exists?(data[:event].id)
    assert_not MenuImport.exists?(data[:menu_import].id)
    assert_not ActiveStorage::Blob.exists?(data[:photo_blob_id])
    assert_not ActiveStorage::Blob.exists?(data[:import_blob_id])
    assert_equal 0, ActiveStorage::Attachment.where(
      record_type: %w[ MenuItem MenuImport ], record_id: [ data[:item].id, data[:menu_import].id ]
    ).count
    # Purge physique RGPD : les fichiers ne doivent plus exister sur le disque
    # (service ActiveStorage `:test`, racine tmp/storage), pas seulement les
    # lignes attachments/blobs en base.
    assert_not File.exist?(data[:photo_file_path]), "fichier photo toujours présent sur le disque"
    assert_not File.exist?(data[:import_file_path]), "fichier import toujours présent sur le disque"
  end

  def assert_all_data_present(data)
    assert Restaurant.exists?(data[:restaurant].id)
    assert User.exists?(data[:user].id)
    assert Session.exists?(data[:session].id)
    assert Category.exists?(data[:category].id)
    assert MenuItem.exists?(data[:item].id)
    assert OptionGroup.exists?(data[:group].id)
    assert Option.exists?(data[:option].id)
    assert Table.exists?(data[:table].id)
    assert Order.exists?(data[:order].id)
    assert OrderRound.exists?(data[:round].id)
    assert OrderItem.exists?(data[:order_item].id)
    assert OrderEvent.exists?(data[:event].id)
    assert MenuImport.exists?(data[:menu_import].id)
    assert ActiveStorage::Blob.exists?(data[:photo_blob_id])
    assert ActiveStorage::Blob.exists?(data[:import_blob_id])
    assert File.exist?(data[:photo_file_path]), "fichier photo retiré à tort du disque"
    assert File.exist?(data[:import_file_path]), "fichier import retiré à tort du disque"
  end

  test "purge un restaurant expiré et toutes ses dépendances (données + pièces jointes)" do
    data = build_restaurant_with_all_data(name: "Expiré", slug: "expire-purge",
      trial_ends_at: 2.days.ago)
    assert File.exist?(data[:photo_file_path]), "prérequis : le fichier photo est sur le disque avant purge"
    assert File.exist?(data[:import_file_path]), "prérequis : le fichier import est sur le disque avant purge"

    counts = PurgeExpiredTrialRestaurantsJob.perform_now

    assert_equal({ purged: 1, failed: 0 }, counts)
    assert_all_data_gone(data)
  end

  test "purge un restaurant expiré sans pièce jointe (plat sans photo, import sans fichier)" do
    restaurant = Restaurant.create!(name: "Sans fichiers", slug: "sans-fichiers-purge",
      trial_ends_at: 2.days.ago)
    category = restaurant.categories.create!(name: "Kebabs")
    item = restaurant.menu_items.create!(category: category, name: "Kebab", price_cents: 850)
    menu_import = restaurant.menu_imports.create!(status: "draft", draft: {})

    counts = PurgeExpiredTrialRestaurantsJob.perform_now

    assert_equal({ purged: 1, failed: 0 }, counts)
    assert_not Restaurant.exists?(restaurant.id)
    assert_not MenuItem.exists?(item.id)
    assert_not MenuImport.exists?(menu_import.id)
  end

  test "ne touche pas un restaurant en essai en cours" do
    data = build_restaurant_with_all_data(name: "En cours", slug: "encours-purge",
      trial_ends_at: 5.days.from_now)

    counts = PurgeExpiredTrialRestaurantsJob.perform_now

    assert_equal({ purged: 0, failed: 0 }, counts)
    assert_all_data_present(data)
  end

  test "ne touche jamais le restaurant hors essai (trial_ends_at nil, seed bipcarte)" do
    seed = restaurants(:bipcarte)
    data = build_restaurant_with_all_data(name: "Pilote", slug: "pilote-purge", trial_ends_at: nil)

    PurgeExpiredTrialRestaurantsJob.perform_now

    assert Restaurant.exists?(seed.id)
    assert User.exists?(users(:admin).id)
    assert_all_data_present(data)
  end

  test "borne : un essai expirant exactement maintenant n'est pas encore purgé" do
    now = Time.utc(2026, 12, 16, 12, 0, 0)
    travel_to now do
      boundary = build_restaurant_with_all_data(name: "Borne", slug: "borne-purge",
        trial_ends_at: now)
      expired = build_restaurant_with_all_data(name: "Dépassé", slug: "depasse-purge",
        trial_ends_at: now - 1.second)

      counts = PurgeExpiredTrialRestaurantsJob.perform_now

      assert_equal({ purged: 1, failed: 0 }, counts)
      assert Restaurant.exists?(boundary[:restaurant].id), "trial_ends_at inclusif"
      assert_not Restaurant.exists?(expired[:restaurant].id)
    end
  end

  test "idempotent : une seconde exécution ne purge rien et ne lève pas" do
    build_restaurant_with_all_data(name: "Expiré", slug: "idempotent-purge",
      trial_ends_at: 1.day.ago)

    assert_equal({ purged: 1, failed: 0 }, PurgeExpiredTrialRestaurantsJob.perform_now)
    second = nil
    assert_nothing_raised { second = PurgeExpiredTrialRestaurantsJob.perform_now }
    assert_equal({ purged: 0, failed: 0 }, second)
  end

  test "un échec n'arrête pas la purge des restaurants suivants et est journalisé sans PII" do
    first = build_restaurant_with_all_data(name: "Premier Secret", slug: "premier-purge",
      trial_ends_at: 2.days.ago)
    second = build_restaurant_with_all_data(name: "Deuxième Secret", slug: "deuxieme-purge",
      trial_ends_at: 2.days.ago)
    FailingRestaurantPurgeJob.failing_restaurant_id = first[:restaurant].id

    log_output = StringIO.new
    previous_logger = Rails.logger
    Rails.logger = Logger.new(log_output)

    begin
      counts = FailingRestaurantPurgeJob.perform_now
    ensure
      Rails.logger = previous_logger
    end

    assert_equal({ purged: 1, failed: 1 }, counts)
    assert_all_data_present(first)
    assert_all_data_gone(second)

    logs = log_output.string
    assert_includes logs, "[PurgeExpiredTrialRestaurantsJob]"
    assert_includes logs, "failed=1"
    assert_includes logs, "restaurant_id=#{first[:restaurant].id}"
    # Seule la classe de l'exception est journalisée : pas le message (qui
    # peut contenir n'importe quelle donnée), ni nom, ni email.
    assert_includes logs, "error=RuntimeError"
    assert_not_includes logs, "error=RuntimeError:"
    assert_not_includes logs, FailingRestaurantPurgeJob::PII_ERROR_MESSAGE
    assert_not_includes logs, "Premier Secret"
    assert_not_includes logs, "premier-purge@example.com"
    assert_not_includes logs, "patron@example.com"
  end

  test "la purge est planifiée chaque nuit à 03:45 en production (config/recurring.yml)" do
    config = YAML.load_file(Rails.root.join("config/recurring.yml"))
    entry = config.dig("production", "purge_expired_trial_restaurants")

    assert_equal "PurgeExpiredTrialRestaurantsJob", entry["class"]
    assert_equal "default", entry["queue"]
    cron = Fugit.parse(entry["schedule"])
    assert_instance_of Fugit::Cron, cron
    assert_equal Time.utc(2026, 12, 16, 3, 45, 0), cron.next_time(Time.utc(2026, 12, 16)).to_t
  end
end
