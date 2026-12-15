require "json"
require "stringio"

# Helpers communs de la matrice de tests du rate limiting (spec §5) :
# - capture des lignes de log structurées rate_limit.* sans PII ;
# - contrôle du contrat 429/503 (Retry-After entier >= 1, cohérent avec within).
module RateLimitTestHelper
  def capture_rate_limit_logs
    io = StringIO.new
    original = Rails.logger
    Rails.logger = ActiveSupport::TaggedLogging.new(Logger.new(io))

    yield

    io.string.lines.filter_map do |line|
      JSON.parse(line)
    rescue JSON::ParserError
      nil
    end.select { |entry| entry.is_a?(Hash) && entry["event"].to_s.start_with?("rate_limit.") }
  ensure
    Rails.logger = original
  end

  # Remplace Rails.cache par un store dont `increment` renvoie nil (cas
  # SolidCache::Store::Failsafe en panne transitoire) pendant le bloc.
  class UnavailableCacheStore
    def increment(*, **)
      nil
    end

    def read(*)
      nil
    end

    def write(*, **)
      false
    end
  end

  def with_unavailable_cache_store
    original = Rails.cache
    Rails.cache = UnavailableCacheStore.new
    yield
  ensure
    Rails.cache = original
  end

  def assert_retry_after_header(within:, response: self.response)
    header = response.headers["Retry-After"]
    assert header.present?, "en-tête Retry-After manquant sur la réponse #{response.status}"
    assert_match(/\A\d+\z/, header.to_s, "Retry-After doit être un entier de secondes")
    seconds = header.to_i
    assert_operator seconds, :>=, 1, "Retry-After doit être >= 1"
    assert_operator seconds, :<=, within.to_i, "Retry-After doit être cohérent avec la fenêtre (#{within})"
    seconds
  end
end
