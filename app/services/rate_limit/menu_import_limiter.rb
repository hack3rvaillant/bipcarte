# frozen_string_literal: true

module RateLimit
  # Étage critique (:database) de l'import de carte (F31 / constat F3 de
  # l'audit, spec §3) : applique la politique `:menu_import` dans une
  # transaction PostgreSQL sous verrou de ligne du restaurant
  # (`SELECT … FOR UPDATE`), toujours fail-closed.
  #
  # Deux plafonds tirés du registre :
  # - `policy.to` imports créés sur `policy.within` (fenêtre glissante sur
  #   `menu_imports.created_at`, un import refusé n'est jamais créé) ;
  # - `policy.in_flight_limit` imports `pending`/`processing` simultanés
  #   (protège Solid Queue : au-delà, aucun job vision n'est enfilé).
  #
  # La vérification et l'écriture (bloc de `reserve`) partagent la même
  # transaction verrouillée : deux POST concurrents du même restaurant sont
  # sérialisés et ne peuvent jamais dépasser le plafond d'imports en attente.
  class MenuImportLimiter
    PENDING_STATUSES = %w[pending processing].freeze

    Result = Struct.new(:decision, :reason, :import, :count, :retry_after, :policy, :key, keyword_init: true) do
      def allowed?
        decision == :allowed
      end

      def rate_limited?
        decision == :rate_limited
      end

      def fail_closed?
        decision == :fail_closed
      end
    end

    def initialize(restaurant, policy: Policies.fetch(:menu_import))
      raise ArgumentError, "Politique #{policy.name} non stockée en base" unless policy.database?

      @restaurant = restaurant
      @policy = policy
      @key = restaurant.id
    end

    # Sous verrou restaurant : si un quota est dépassé, retourne un refus sans
    # exécuter le bloc (ni validation du fichier, ni attachement, ni job) ;
    # sinon exécute le bloc (création de l'import) et rend le résultat autorisé.
    # Toute panne PostgreSQL est convertie en refus fail-closed (503 côté
    # contrôleur), jamais en passage silencieux.
    def reserve(now: Time.current)
      refusal = nil
      created = nil

      ActiveRecord::Base.transaction do
        @restaurant.lock!
        refusal = evaluate(now: now)
        next if refusal

        created = yield
      end

      refusal || Result.new(decision: :allowed, import: created, policy: @policy, key: @key)
    rescue ActiveRecord::ConnectionNotEstablished, ActiveRecord::StatementInvalid, PG::Error => error
      store_unavailable_result(error)
    end

    private

      # Retourne nil si la requête est admise, un Result de refus sinon.
      def evaluate(now:)
        pending_count = @restaurant.menu_imports.where(status: PENDING_STATUSES).count
        if pending_count >= @policy.in_flight_limit
          retry_after = RetryAfter.from_within(@policy.within)
          Log.rejected(policy: @policy, key: @key, count: pending_count,
                       retry_after: retry_after, reason: :in_flight)
          return refused(:in_flight, count: pending_count, retry_after: retry_after)
        end

        window_start = now - @policy.within_duration
        timestamps = @restaurant.menu_imports.where("created_at > ?", window_start)
          .order(:created_at).pluck(:created_at)
        if timestamps.size >= @policy.to
          retry_after = RetryAfter.compute(timestamps.first + @policy.within_duration,
                                           now: now, within: @policy.within)
          Log.rejected(policy: @policy, key: @key, count: timestamps.size,
                       retry_after: retry_after, reason: :hourly)
          return refused(:hourly, count: timestamps.size, retry_after: retry_after)
        end

        Log.allowed(policy: @policy, key: @key, count: timestamps.size)
        nil
      end

      def refused(reason, count:, retry_after:)
        Result.new(decision: :rate_limited, reason: reason, count: count,
                   retry_after: retry_after, policy: @policy, key: @key)
      end

      def store_unavailable_result(error)
        Log.store_unavailable(policy: @policy, key: @key, decision: "fail_closed",
                              error_class: error.class)
        Result.new(decision: :fail_closed, reason: :store_unavailable,
                   retry_after: RetryAfter.from_within(@policy.within),
                   policy: @policy, key: @key)
      end
  end
end
