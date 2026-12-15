# Brouillon d'import de carte (F31). Un import appartient à un restaurant et
# porte le fichier source (photo/PDF, ActiveStorage privé) + le brouillon JSON
# extrait par MenuImportVision. Rien n'est publié tant que le gérant n'a pas
# cliqué « Publier la carte » : publish! est la seule porte vers Category/MenuItem.
class MenuImport < ApplicationRecord
  include AASM

  STATUSES = %w[pending processing draft failed abandoned published].freeze
  ABANDONABLE_STATUSES = %w[pending processing draft failed].freeze

  belongs_to :restaurant
  has_one_attached :file

  validates :status, inclusion: { in: STATUSES }
  validates :attempts, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  after_update_commit :broadcast_status_update, if: :saved_change_to_status?

  # State machine des statuts d'import de carte (COM-85), persistée sur la
  # colonne string `status` existante. Les événements AASM portent des noms
  # propres pour ne pas écraser l'API publique existante (mark_processing!,
  # mark_draft!, mark_failed!, abandon!, publish!).
  aasm column: :status, whiny_transitions: true, whiny_persistence: true do
    state :pending, initial: true
    state :processing
    state :draft
    state :failed
    state :abandoned
    state :published

    # Le job peut (re)lancer un import pending, processing ou failed.
    event :start_processing do
      transitions from: %i[pending processing failed], to: :processing
    end

    event :complete_draft do
      transitions from: :processing, to: :draft
    end

    # Un échec est possible pendant l'extraction (processing) ou sur un
    # brouillon, et rejouable sur un import déjà failed.
    event :fail_import do
      transitions from: %i[processing draft failed], to: :failed
    end

    event :mark_abandoned do
      transitions from: ABANDONABLE_STATUSES.map(&:to_sym), to: :abandoned
    end

    event :mark_published do
      transitions from: :draft, to: :published
    end
  end

  # API publique unique : les événements AASM restent internes (aasm.fire!).
  private :start_processing, :start_processing!, :start_processing_without_validation!,
          :complete_draft, :complete_draft!, :complete_draft_without_validation!,
          :fail_import, :fail_import!, :fail_import_without_validation!,
          :mark_abandoned, :mark_abandoned!, :mark_abandoned_without_validation!,
          :mark_published, :mark_published!, :mark_published_without_validation!

  # Un échec d'extraction oriente le gérant vers la saisie manuelle (F30).
  def manual_entry_required?
    failed?
  end

  def mark_processing!
    assign_attributes(error_code: nil, error_message: nil)
    aasm.fire!(:start_processing)
  end

  def mark_draft!(draft_hash)
    assign_attributes(draft: draft_hash, error_code: nil, error_message: nil)
    aasm.fire!(:complete_draft)
  end

  def mark_failed!(error)
    assign_attributes(draft: {}, error_code: error_code_for(error),
                      error_message: user_message_for(error))
    aasm.fire!(:fail_import)
  end

  # Utilisé par MenuImportJob : un abandon (ou une publication) survenu pendant
  # l'appel vision ne doit jamais être écrasé par un échec.
  def mark_failed_if_processing!(error)
    reload
    return false unless processing?

    mark_failed!(error)
    true
  end

  # N'abandonne qu'un import encore en cours de cycle de vie : un import publié
  # (ou déjà abandonné) n'est jamais rétrogradé. Retourne false sinon.
  def abandon!
    abandoned = false
    with_lock do
      if may_mark_abandoned?
        aasm.fire!(:mark_abandoned)
        abandoned = true
      end
    end
    purge_file if abandoned
    abandoned
  end

  # Publie le brouillon dans la carte du restaurant, en transaction : catégories
  # (réutilisées si le nom existe déjà), plats et options. Retourne false et
  # laisse le brouillon intact en cas d'erreur de validation.
  #
  # Idempotence concurrente : le statut est relu sous verrou (restaurant.with_lock)
  # avant toute création. Deux POST « Publier » simultanés (double-tap, deux
  # onglets) ne créent donc qu'une seule série de plats ; le second appel
  # échoue sans rien créer.
  def publish!
    return false unless draft?
    return false unless publishable_draft?

    published = false
    transaction do
      restaurant.with_lock do
        reload
        unless draft?
          errors.add(:base, "Cet import a déjà été publié ou n'est plus un brouillon.")
          next
        end
        next unless publishable_draft?

        draft_categories.each do |category_data|
          category = find_or_create_category(category_data["name"])
          category_items(category_data).each do |item_data|
            create_menu_item!(category, item_data)
          end
        end
        aasm.fire!(:mark_published)
        published = true
      end
    end
    return false unless published

    purge_file
    true
  rescue ActiveRecord::RecordInvalid => e
    errors.add(:base, e.record.errors.full_messages.to_sentence.presence || I18n.t("bipcarte.flash.admin.menu_imports.publish_failed"))
    false
  end

  private

    def broadcast_status_update
      broadcast_replace_to [ restaurant, self ], target: "menu_import_state",
        renderable: Admin::MenuImportStateComponent.new(menu_import: self)
    end

    def purge_file
      file.purge_later if file.attached?
    end

    def draft_categories
      Array(draft["categories"])
    end

    def category_items(category_data)
      Array(category_data["items"])
    end

    def publishable_draft?
      ok = draft_categories.any? { |c| c["name"].to_s.strip.present? && category_items(c).any? { |i| i["name"].to_s.strip.present? } }
      errors.add(:base, "Le brouillon ne contient aucun plat à publier.") unless ok
      ok
    end

    def find_or_create_category(name)
      category = restaurant.categories.find_by(name: name.to_s.strip)
      return category if category

      restaurant.categories.create!(name: name.to_s.strip,
        position: (restaurant.categories.maximum(:position) || -1) + 1)
    end

    def create_menu_item!(category, item_data)
      item = restaurant.menu_items.create!(
        category: category,
        name: item_data["name"].to_s.strip,
        description: item_data["description"].to_s.strip.presence,
        price_cents: item_data["price_cents"],
        station: MenuItem::STATIONS.include?(item_data["station"]) ? item_data["station"] : "cuisine",
        available: true,
        position: (category.menu_items.maximum(:position) || -1) + 1
      )
      Array(item_data["options"]).each_with_index do |group_data, group_index|
        group = item.option_groups.create!(
          name: group_data["name"],
          required: group_data["required"] == true,
          min_sel: group_data["min_sel"].to_i,
          max_sel: group_data["max_sel"].to_i,
          position: group_index
        )
        Array(group_data["options"]).each_with_index do |option_data, option_index|
          group.options.create!(
            name: option_data["name"],
            price_delta_cents: option_data["price_delta_cents"].to_i,
            position: option_index
          )
        end
      end
    end

    def error_code_for(error)
      case error
      when MenuImportVision::NotConfigured then "not_configured"
      when MenuImportVision::TimeoutError then "timeout"
      when MenuImportVision::TransientError then "vision_unavailable"
      when MenuImportVision::InvalidResponse then "invalid_response"
      else "unexpected_error"
      end
    end

    def user_message_for(error)
      case error
      when MenuImportVision::NotConfigured
        "L'extraction automatique n'est pas disponible pour le moment. Saisissez votre carte manuellement."
      when MenuImportVision::TimeoutError, MenuImportVision::TransientError
        "Le service d'extraction n'a pas répondu à temps ou est momentanément indisponible. " \
          "Saisissez votre carte manuellement, ou réessayez plus tard."
      when MenuImportVision::InvalidResponse
        "La carte n'a pas pu être lue automatiquement. Saisissez votre carte manuellement."
      else
        "L'extraction a échoué. Saisissez votre carte manuellement."
      end
    end
end
