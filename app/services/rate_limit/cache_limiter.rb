# frozen_string_literal: true

module RateLimit
  # Étage cache (:cache) : incrémente un compteur à fenêtre fixe dans le store
  # (Rails.cache / Solid Cache) et applique la politique du registre :
  # - compteur > to ⇒ :rate_limited (Retry-After calculé sur la fin de fenêtre) ;
  # - store indisponible (increment nil ou exception) ⇒ :fail_closed (503 à
  #   charge du contrôleur) ou :fail_open (requête traitée, log vérifié).
  #
  # L'état du store n'est jamais exposé en clair : la clé de cache et les logs
  # utilisent un hachage de la clé applicative (IP, email, jeton…).
  class CacheLimiter
    Result = Struct.new(:decision, :count, :retry_after, :policy, :key, keyword_init: true) do
      def allowed?
        decision == :allowed || decision == :fail_open
      end

      def rate_limited?
        decision == :rate_limited
      end

      def fail_closed?
        decision == :fail_closed
      end
    end

    def initialize(policy, key:, store: Rails.cache)
      raise ArgumentError, "Politique #{policy.name} non stockée en cache" unless policy.cache?

      @policy = policy
      @key = key.to_s
      @store = StoreWrapper.new(store: store)
    end

    def check
      count = @store.increment(counter_key, expires_in: @policy.within_duration)
      return unavailable_result if count.nil?

      reset_at = window_reset_at(count)
      retry_after = RetryAfter.compute(reset_at, within: @policy.within)

      if count > @policy.to
        Log.rejected(policy: @policy, key: @key, count: count, retry_after: retry_after)
        result(:rate_limited, count: count, retry_after: retry_after)
      else
        Log.allowed(policy: @policy, key: @key, count: count)
        result(:allowed, count: count, retry_after: retry_after)
      end
    end

    # Contrôle du seuil SANS incrément : pour les compteurs alimentés uniquement
    # sur événement (ex. échecs de login par compte). Une lecture en erreur est
    # traitée comme un store indisponible (fail_closed/fail_open selon la politique).
    def peek
      count = @store.read(counter_key)
      return unavailable_result if @store.last_error

      count = count.to_i
      reset_at = stored_reset_at || (Time.current + @policy.within_duration)
      retry_after = RetryAfter.compute(reset_at, within: @policy.within)

      if count >= @policy.to
        Log.rejected(policy: @policy, key: @key, count: count, retry_after: retry_after)
        result(:rate_limited, count: count, retry_after: retry_after)
      else
        result(:allowed, count: count, retry_after: retry_after)
      end
    end

    # Incrémente le compteur sans décider (ex. enregistrement d'un échec de
    # login). Un store indisponible reste traité selon la politique.
    def record_event
      count = @store.increment(counter_key, expires_in: @policy.within_duration)
      return unavailable_result if count.nil?

      window_reset_at(count)
      result(:allowed, count: count, retry_after: RetryAfter.from_within(@policy.within))
    end

    # Remet le compteur à zéro (login réussi). Meilleur effort : une erreur de
    # suppression est journalisée sans bloquer la requête authentifiée.
    def reset
      error = nil
      [ counter_key, reset_key ].each do |key|
        @store.delete(key)
        error ||= @store.last_error
      end
      if error
        Log.store_unavailable(policy: @policy, key: @key, decision: "fail_open",
                              error_class: error.class)
      end
      result(:allowed, count: 0, retry_after: RetryAfter.from_within(@policy.within))
    end

    private

    def counter_key
      "rate_limit:#{@policy.name}:#{Log.key_hash(@key)}"
    end

    def reset_key
      "#{counter_key}:reset_at"
    end

    def stored_reset_at
      stored = @store.read(reset_key)
      stored ? Time.at(stored) : nil
    end

    # Fenêtre fixe ancrée au premier POST : le reset_at est écrit au 1er compteur
    # (count == 1), relu ensuite, et réécrit s'il a disparu du store en cours de
    # fenêtre (éviction LRU, TTL, write en échec) pour que Retry-After continue
    # de désigner la vraie fin de fenêtre au lieu de repartir de now + within.
    def window_reset_at(count)
      stored = stored_reset_at
      return stored if stored && count > 1

      reset_at = Time.current + @policy.within_duration
      @store.write(reset_key, reset_at.to_f, expires_in: @policy.within_duration)
      reset_at
    end

    def unavailable_result
      decision = @policy.fail_closed? ? :fail_closed : :fail_open
      Log.store_unavailable(policy: @policy, key: @key, decision: decision, error_class: @store.last_error&.class)
      result(decision, count: nil, retry_after: RetryAfter.from_within(@policy.within))
    end

    def result(decision, count:, retry_after:)
      Result.new(decision: decision, count: count, retry_after: retry_after, policy: @policy, key: @key)
    end
  end
end
