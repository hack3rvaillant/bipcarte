# frozen_string_literal: true

require "digest"
require "json"

module RateLimit
  # Journalisation structurée du rate limiting (spec §2.4, ticket T1 point 5).
  #
  # Une ligne JSON par événement, sans PII ni corps de requête : seuls le nom de
  # la politique, la clé HACHÉE (jamais l'IP, l'email ou le jeton brut), le
  # compteur et la décision sont émis.
  module Log
    module_function

    def key_hash(key)
      Digest::SHA256.hexdigest(key.to_s)[0, 16]
    end

    def allowed(policy:, key:, count: nil)
      write(:info, "rate_limit.allowed", policy: policy.name, key_hash: key_hash(key),
            count: count, decision: "allowed")
    end

    def rejected(policy:, key:, count:, retry_after:, reason: nil)
      payload = { policy: policy.name, key_hash: key_hash(key), count: count, to: policy.to,
                  within: policy.within, retry_after: retry_after, decision: "rate_limited" }
      payload[:reason] = reason.to_s if reason
      write(:warn, "rate_limit.rejected", payload)
    end

    def store_unavailable(policy:, key:, decision:, error_class: nil)
      write(:warn, "rate_limit.store_unavailable", policy: policy.name, key_hash: key_hash(key),
            fail_mode: policy.fail_mode.to_s, decision: decision.to_s,
            error_class: error_class && error_class.name,
            reason: error_class ? "exception" : "increment_returned_nil")
    end

    def write(level, event, payload)
      Rails.logger.public_send(level, JSON.generate({ event: event }.merge(payload)))
    end
    private_class_method :write
  end
end
