# frozen_string_literal: true

require "rubocop"

module RuboCop
  module Cop
    module Bipcarte
      # Interdit le rate limiting en dehors du registre unique RateLimit::Policies
      # (app/services/rate_limit/policies.rb), sauf dans le module RateLimit et
      # les tests :
      # - aucun appel à la macro Rails `rate_limit` ;
      # - aucune constante de seuil de rate limiting (RATE_LIMIT_MAX,
      #   STAFF_RATE_LIMIT_WINDOW, LOGIN_RATE_LIMIT_TO…) en dur ; les alias qui
      #   référencent explicitement RateLimit::Policies sont autorisés.
      # Toute nouvelle limite passe par le registre, sinon la CI échoue.
      class RateLimitPolicy < Base
        MSG = "Rate limiting hors registre : déclare la politique dans " \
              "RateLimit::Policies (app/services/rate_limit/policies.rb) puis passe par " \
              "RateLimit::CacheLimiter ou PlaceOrder ; ni `rate_limit` Rails ni seuil en dur " \
              "hors du registre."

        RESTRICT_ON_SEND = %i[rate_limit].freeze
        THRESHOLD_CONSTANT_PATTERN = /\A(?:[A-Z0-9]+_)?RATE_LIMIT_(?:MAX|TO|WINDOW|WITHIN|LIMIT|SECONDS)\z/

        def on_send(node)
          return if allowed_path?

          add_offense(node.loc.selector)
        end

        def on_casgn(node)
          return if allowed_path?
          return unless threshold_constant?(node)
          return if registry_reference?(node)

          add_offense(node.loc.name)
        end

        private

        def allowed_path?
          path = processed_source&.path.to_s
          return true if path.match?(%r{(\A|/)app/services/rate_limit/})
          return true if path.match?(%r{(\A|/)test(/|\z)})

          false
        end

        def threshold_constant?(node)
          THRESHOLD_CONSTANT_PATTERN.match?(node.children[1].to_s)
        end

        def registry_reference?(node)
          value = node.children[2]
          return false unless value

          [ value, *value.each_descendant ].any? do |descendant|
            descendant.const_type? && descendant.const_name.split("::").first == "RateLimit"
          end
        end
      end
    end
  end
end
