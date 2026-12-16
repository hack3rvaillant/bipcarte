class Restaurant < ApplicationRecord
  # Mode de service de l'établissement (COM-152) : exclusif, bascule à tout
  # moment depuis l'admin, jamais figé par commande.
  SERVICE_MODES = %w[comptoir service_table].freeze

  # Ordre de suppression important : les commandes d'abord (elles référencent tables
  # et plats en restrict_with_error), puis les plats, catégories et tables.
  has_many :orders, dependent: :destroy
  has_many :menu_items, dependent: :destroy
  has_many :tables, dependent: :destroy
  has_many :categories, -> { order(:position) }, dependent: :destroy
  has_many :menu_imports, dependent: :destroy
  has_many :users, dependent: :destroy

  validates :name, presence: true
  validates :slug, presence: true, uniqueness: true, format: { with: /\A[a-z0-9-]+\z/ }
  validates :service_mode, inclusion: { in: SERVICE_MODES }

  before_validation :assign_slug, if: -> { slug.blank? && name.present? }

  def comptoir?
    service_mode == "comptoir"
  end

  def service_table?
    service_mode == "service_table"
  end

  # Libellé du mode pour l'admin (« Enlèvement au comptoir » / « Service à table »).
  def service_mode_label
    I18n.t("bipcarte.service_modes.#{service_mode}")
  end

  # Libellé court pour le personnel (KDS et ticket) : sait s'il appelle ou apporte.
  def kitchen_service_mode_label
    I18n.t("bipcarte.kitchen_service_modes.#{service_mode}")
  end

  # NULL = restaurant hors essai (seed `bipcarte`, futurs pilotes).
  # `trial?` = essai EN COURS (date de fin renseignée et non échue) ; un essai
  # expiré n'est donc pas `trial?` mais `trial_expired?`. Les deux prédicats sont
  # disjoints : T4 peut gater sur `trial?` sans laisser passer un essai échu.
  # Borne : `trial_ends_at` est inclusif (expiré seulement une fois la date
  # strictement dépassée), conformément à `trial_ends_at&.past?` du ticket.
  def trial?
    trial_ends_at.present? && !trial_expired?
  end

  def trial_expired?
    trial_ends_at.present? && trial_ends_at.past?
  end

  def to_param
    slug
  end

  private
    # Le slug n'est jamais saisi par le gérant : il est dérivé du nom, avec un
    # suffixe numérique si le slug de base est déjà pris (aucune collision → 500).
    def assign_slug
      base = name.to_s.parameterize.presence || "restaurant"
      candidate = base
      suffix = 2
      while Restaurant.where.not(id: id).exists?(slug: candidate)
        candidate = "#{base}-#{suffix}"
        suffix += 1
      end
      self.slug = candidate
    end
end
