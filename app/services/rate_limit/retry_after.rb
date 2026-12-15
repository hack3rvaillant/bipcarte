# frozen_string_literal: true

module RateLimit
  # Calcule la valeur de l'en-tête Retry-After (et du champ JSON retry_after) :
  # entier de secondes restantes avant la fin de la fenêtre, toujours >= 1 et
  # borné par la fenêtre `within` (spec §2.3, matrice §5 point 2).
  module RetryAfter
    module_function

    def compute(reset_at, now: Time.current, within:)
      remaining = (reset_at - now).ceil
      remaining.clamp(1, [ within.to_i, 1 ].max)
    end

    def from_within(within)
      [ within.to_i, 1 ].max
    end
  end
end
