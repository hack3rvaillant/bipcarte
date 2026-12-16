# frozen_string_literal: true

module RateLimit
  # Registre UNIQUE des politiques de rate limiting de Bipcarte (spec
  # docs/architecture/spec-rate-limiting.md §2.2 et §3, doc
  # docs/architecture/rate-limiting.md).
  #
  # Toute surface limitée déclare ici son seuil (`to`), sa fenêtre (`within`,
  # en secondes), sa clé (`key`), son stockage (`storage`: :database | :cache),
  # sa politique de panne (`fail_mode`: :fail_closed | :fail_open) et son format
  # de réponse (`response`). Aucun seuil ne doit être écrit ailleurs : le cop
  # Bipcarte/RateLimitPolicy (severity error) le refuse.
  #
  # - Étage critique (:database) : PostgreSQL, verrou SELECT … FOR UPDATE,
  #   toujours fail-closed.
  # - Étage bord (:cache) : Rails.cache (Solid Cache en prod), panne explicite
  #   par politique via RateLimit::CacheLimiter / RateLimit::StoreWrapper.
  module Policies
    Policy = Struct.new(:name, :to, :within, :storage, :key, :fail_mode, :response, :in_flight_limit, keyword_init: true) do
      def initialize(**attributes)
        super(**attributes)
        validate!
        freeze
      end

      def within_duration
        within.seconds
      end

      def cache?
        storage == :cache
      end

      def database?
        storage == :database
      end

      def fail_closed?
        fail_mode == :fail_closed
      end

      def fail_open?
        fail_mode == :fail_open
      end

      private
        def validate!
          raise ArgumentError, "Politique invalide (name) : #{name.inspect}" unless name.is_a?(Symbol)
          raise ArgumentError, "Politique #{name} : to doit être un entier > 0" unless to.is_a?(Integer) && to.positive?
          raise ArgumentError, "Politique #{name} : within doit être un entier > 0" unless within.is_a?(Integer) && within.positive?
          raise ArgumentError, "Politique #{name} : stockage inconnu #{storage.inspect}" unless STORAGES.include?(storage)
          raise ArgumentError, "Politique #{name} : fail_mode inconnu #{fail_mode.inspect}" unless FAIL_MODES.include?(fail_mode)
          raise ArgumentError, "Politique #{name} : réponse inconnue #{response.inspect}" unless RESPONSES.include?(response)
          raise ArgumentError, "Politique #{name} : l'étage :database est toujours :fail_closed" if database? && !fail_closed?
          return if in_flight_limit.nil?
          raise ArgumentError, "Politique #{name} : in_flight_limit doit être un entier > 0" unless in_flight_limit.is_a?(Integer) && in_flight_limit.positive?
          raise ArgumentError, "Politique #{name} : in_flight_limit réservé à l'étage :database" unless database?
        end
    end

    STORAGES = %i[database cache].freeze
    FAIL_MODES = %i[fail_closed fail_open].freeze
    RESPONSES = %i[json_429 html_429 redirect_alert service_unavailable].freeze

    REGISTRY = {
      # Commande client QR : 1 commande / 5 s / table, base + verrou table.
      customer_order: Policy.new(
        name: :customer_order, to: 1, within: 5, storage: :database,
        key: :table_id, fail_mode: :fail_closed, response: :json_429
      ),
      # Anti-flood panier invalide sur la commande client QR : 20 POST / 60 s /
      # table, toutes réponses confondues (y compris 422 et clé d'idempotence
      # trop longue), compté avant la validation du panier ; cache, fail-open
      # journalisé. Le quota 1 commande / 5 s / table en base reste prioritaire.
      customer_order_anti_flood: Policy.new(
        name: :customer_order_anti_flood, to: 20, within: 60, storage: :cache,
        key: :table_id, fail_mode: :fail_open, response: :json_429
      ),
      # Commande staff : 30 commandes / 60 s / restaurant (plafond global,
      # décision board du 15/12/2026), base + verrou restaurant.
      staff_order: Policy.new(
        name: :staff_order, to: 30, within: 60, storage: :database,
        key: :restaurant_id, fail_mode: :fail_closed, response: :html_429
      ),
      # Import de carte (F31) : 5 imports / 60 min / restaurant ET au plus 2
      # imports `pending`/`processing` en parallèle (plafond de jobs en attente
      # pour protéger Solid Queue), base + verrou restaurant, fail-closed.
      menu_import: Policy.new(
        name: :menu_import, to: 5, within: 3600, storage: :database,
        key: :restaurant_id, fail_mode: :fail_closed, response: :html_429,
        in_flight_limit: 2
      ),
      # Login gérant — IP : 10 POST / 3 min / IP (succès inclus), cache, fail-closed.
      admin_login_ip: Policy.new(
        name: :admin_login_ip, to: 10, within: 180, storage: :cache,
        key: :remote_ip, fail_mode: :fail_closed, response: :html_429
      ),
      # Login gérant — compte : 5 échecs / 15 min / email normalisé (strip.downcase),
      # clé = hash de l'email (jamais l'email en clair), cache, fail-closed.
      # Seul un POST en échec incrémente le compteur ; un succès le remet à zéro.
      admin_login_account: Policy.new(
        name: :admin_login_account, to: 5, within: 900, storage: :cache,
        key: :email_hash, fail_mode: :fail_closed, response: :html_429
      ),
      # Suppression de compte (COM-148, durcissement de COM-130) : 5 DELETE /
      # 15 min / utilisateur connecté (`user_id`, clé hachée), cache,
      # fail-closed ⇒ 503. Chaque tentative de confirmation du mot de passe
      # compte (réussie ou non) : au-delà, 429 HTML + Retry-After, aucune
      # suppression. Empêche le bruteforce du mot de passe sur un cookie de
      # session admin valide.
      admin_account_delete: Policy.new(
        name: :admin_account_delete, to: 5, within: 900, storage: :cache,
        key: :user_id, fail_mode: :fail_closed, response: :html_429
      ),
      # Formulaire de démo : 5 POST / 10 min / IP, cache, fail-open.
      demo_request_ip: Policy.new(
        name: :demo_request_ip, to: 5, within: 600, storage: :cache,
        key: :remote_ip, fail_mode: :fail_open, response: :redirect_alert
      ),
      # Inscription self-service : 5 POST / 10 min / IP, cache, fail-open.
      registration_ip: Policy.new(
        name: :registration_ip, to: 5, within: 600, storage: :cache,
        key: :remote_ip, fail_mode: :fail_open, response: :html_429
      ),
      # Seeder de démo en 1 clic (T2 / COM-129) : 10 POST / 60 min / restaurant,
      # cache, fail-open journalisé, 429 HTML + Retry-After.
      demo_data: Policy.new(
        name: :demo_data, to: 10, within: 3600, storage: :cache,
        key: :restaurant_id, fail_mode: :fail_open, response: :html_429
      ),
      # Polling de disponibilité des plats (F28) : 30 GET / 60 s / jeton de
      # table (clé hachée), cache, fail-open. Le polling normal (≤ 12/min)
      # reste sous le seuil.
      menu_availability: Policy.new(
        name: :menu_availability, to: 30, within: 60, storage: :cache,
        key: :table_token, fail_mode: :fail_open, response: :json_429
      ),
      # Page carte client : 60 GET / 60 s / IP, cache, fail-open.
      customer_menu: Policy.new(
        name: :customer_menu, to: 60, within: 60, storage: :cache,
        key: :remote_ip, fail_mode: :fail_open, response: :html_429
      ),
      # Enveloppe des espaces authentifiés (KDS, staff, back-office admin) :
      # 300 requêtes / 60 s / utilisateur connecté (toutes méthodes
      # confondues), cache, fail-open.
      authenticated_envelope: Policy.new(
        name: :authenticated_envelope, to: 300, within: 60, storage: :cache,
        key: :user_id, fail_mode: :fail_open, response: :html_429
      )
    }.freeze

    class << self
      def fetch(name)
        REGISTRY.fetch(name.to_sym) do
          raise KeyError, "Politique de rate limiting inconnue : #{name.inspect}"
        end
      end
      alias_method :[], :fetch

      def all
        REGISTRY.values
      end

      def names
        REGISTRY.keys
      end
    end
  end
end
