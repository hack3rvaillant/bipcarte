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

    private

    def counter_key
      "rate_limit:#{@policy.name}:#{Log.key_hash(@key)}"
    end

    def reset_key
      "#{counter_key}:reset_at"
    end

    # Fenêtre fixe ancrée au premier POST : le reset_at est écrit au 1er compteur
    # (count == 1), relu ensuite, et réécrit s'il a disparu du store en cours de
    # fenêtre (éviction LRU, TTL, write en échec) pour que Retry-After continue
    # de désigner la vraie fin de fenêtre au lieu de repartir de now + within.
    def window_reset_at(count)
      stored = @store.read(reset_key)
      return Time.at(stored) if stored && count > 1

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
