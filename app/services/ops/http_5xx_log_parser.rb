require "time"

module Ops
  # Parseur des lignes « Completed <status> » du journal Rails (production.log)
  # pour Http5xxSpikeAlertJob (COM-42, runbook : docs/ops/alerting.md).
  #
  # Le résultat ne contient que des compteurs et la borne de fenêtre : jamais de
  # route, de token de table, de paramètre ni d'IP (aucune PII).
  class Http5xxLogParser
    Result = Struct.new(:total_requests, :server_errors, :window_started_at, keyword_init: true) do
      def error_percent
        return 0.0 if total_requests.zero?

        (server_errors * 100.0 / total_requests).round(1)
      end
    end

    # Exemple de ligne Rails (TaggedLogging) :
    #   I, [2026-12-14T23:00:00.123456 #42] INFO -- : [req-id] Completed 500 Internal Server Error in 23ms
    TIMESTAMP_PATTERN = /\A[A-Z], \[(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:?\d{2})?)/
    COMPLETED_STATUS_PATTERN = /Completed (\d{3})\b/

    def initialize(window_minutes: 5, now: Time.current)
      @window_minutes = [ window_minutes.to_i, 1 ].max
      @now = now
    end

    # `lines` : énumérable de lignes de log (String). Retourne un Result.
    def call(lines)
      window_started_at = @now - (@window_minutes * 60)
      total = 0
      server_errors = 0

      lines.each do |line|
        timestamp = line_timestamp(line)
        next if timestamp.nil? || timestamp < window_started_at || timestamp > @now

        status_match = COMPLETED_STATUS_PATTERN.match(line)
        next unless status_match

        total += 1
        server_errors += 1 if status_match[1].start_with?("5")
      end

      Result.new(total_requests: total, server_errors: server_errors, window_started_at: window_started_at)
    end

    private
      def line_timestamp(line)
        match = TIMESTAMP_PATTERN.match(line)
        return nil unless match

        Time.parse(match[1]).utc
      rescue ArgumentError
        nil
      end
  end
end
