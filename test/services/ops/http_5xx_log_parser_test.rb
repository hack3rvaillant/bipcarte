require "test_helper"

# Parseur des lignes de log Rails (production.log) pour la détection de pics 5xx
# (COM-42, docs/ops/alerting.md). Aucune PII : le résultat ne contient que des
# compteurs et la borne de fenêtre, jamais de route ni de token.
class OpsHttp5xxLogParserTest < ActiveSupport::TestCase
  NOW = Time.utc(2026, 12, 15, 10, 0, 0)

  def completed_line(status, at:, request_id: "req-1")
    "I, [#{at.utc.iso8601(6)} ##{Process.pid}] INFO -- : [#{request_id}] " \
      "Completed #{status} #{status.between?(500, 599) ? 'Internal Server Error' : 'OK'} in 12ms"
  end

  def parse(lines, window_minutes: 5, now: NOW)
    Ops::Http5xxLogParser.new(window_minutes: window_minutes, now: now).call(lines)
  end

  test "compte les 5xx et le total des requêtes terminées dans la fenêtre" do
    lines = [
      completed_line(200, at: NOW - 60),
      completed_line(200, at: NOW - 30),
      completed_line(500, at: NOW - 20),
      completed_line(503, at: NOW - 10),
      completed_line(404, at: NOW - 5)
    ]

    result = parse(lines)

    assert_equal 5, result.total_requests
    assert_equal 2, result.server_errors
    assert_equal 40.0, result.error_percent
    assert_equal NOW - 300, result.window_started_at
  end

  test "ignore les lignes hors fenêtre, non terminées et malformées" do
    lines = [
      completed_line(500, at: NOW - 6.minutes),
      completed_line(500, at: NOW - 301),
      "Started GET \"/r/bipcarte/t/secret-token\" for 127.0.0.1",
      "garbage line",
      "",
      completed_line(200, at: NOW - 10)
    ]

    result = parse(lines)

    assert_equal 1, result.total_requests
    assert_equal 0, result.server_errors
    assert_equal 0.0, result.error_percent
  end

  test "une ligne horodatée sans Completed (Started, render, etc.) est ignorée" do
    lines = [
      "I, [#{NOW.utc.iso8601(6)} #42] INFO -- : [req-1] Started GET \"/r/bipcarte/t/secret\" for 127.0.0.1",
      completed_line(200, at: NOW - 1)
    ]

    result = parse(lines)

    assert_equal 1, result.total_requests
    assert_equal 0, result.server_errors
  end

  test "un horodatage invalide est ignoré sans lever" do
    lines = [
      "I, [2026-99-99T99:99:99 #42] INFO -- : Completed 500 Internal Server Error in 2ms",
      completed_line(200, at: NOW - 1)
    ]

    result = parse(lines)

    assert_equal 1, result.total_requests
    assert_equal 0, result.server_errors
  end

  test "le bord de fenêtre est inclus et une ligne sans horodatage est ignorée" do
    lines = [
      completed_line(500, at: NOW - 300),
      "Completed 500 Internal Server Error in 3ms"
    ]

    result = parse(lines)

    assert_equal 1, result.total_requests
    assert_equal 1, result.server_errors
  end

  test "le résultat ne contient aucune route ni token (aucune PII)" do
    lines = [
      completed_line(500, at: NOW - 10, request_id: "req-secret-token")
    ]

    result = parse(lines)

    assert_equal %i[total_requests server_errors window_started_at], result.members
    refute_includes result.inspect, "secret-token"
  end

  test "aucune requête : pourcentage 0 sans division par zéro" do
    result = parse([])

    assert_equal 0, result.total_requests
    assert_equal 0.0, result.error_percent
  end
end
