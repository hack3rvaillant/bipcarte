require "test_helper"

# Tests unitaires de l'étage base de l'import de carte (T3 / COM-124) :
# registre, quota horaire, plafond in-flight, isolation, journalisation sans
# PII, fail-closed.
class RateLimitMenuImportLimiterTest < ActiveSupport::TestCase
  include ActiveSupport::Testing::TimeHelpers

  setup do
    @restaurant = restaurants(:bipcarte)
    @policy = RateLimit::Policies.fetch(:menu_import)
  end

  def limiter(restaurant = @restaurant)
    RateLimit::MenuImportLimiter.new(restaurant)
  end

  def reserve_pending(restaurant = @restaurant, now: Time.current)
    limiter(restaurant).reserve(now: now) { restaurant.menu_imports.create!(status: "pending") }
  end

  test "politique : 5 imports / 60 min / restaurant, 2 en vol, base, fail-closed, 429 HTML" do
    assert_equal 5, @policy.to
    assert_equal 3600, @policy.within
    assert_equal 2, @policy.in_flight_limit
    assert_equal :restaurant_id, @policy.key
    assert @policy.database?
    assert @policy.fail_closed?
    assert_equal :html_429, @policy.response
    assert_equal 1.hour, @policy.within_duration
  end

  test "refuse uniquement un import de l'étage base" do
    cache_policy = RateLimit::Policies.fetch(:demo_request_ip)
    assert_raises(ArgumentError) { RateLimit::MenuImportLimiter.new(@restaurant, policy: cache_policy) }
  end

  test "admet deux imports puis refuse le 3e en vol, sans créer d'import" do
    first = reserve_pending
    second = reserve_pending
    assert first.allowed?
    assert second.allowed?

    refused = limiter.reserve { @restaurant.menu_imports.create!(status: "pending") }

    assert refused.rate_limited?
    assert_equal :in_flight, refused.reason
    assert_equal 2, refused.count
    assert_equal @policy.within, refused.retry_after
    assert_equal 2, @restaurant.menu_imports.count
  end

  test "admet 5 imports terminés sur 60 min puis refuse le 6e avec Retry-After sur la fin de fenêtre" do
    travel_to Time.zone.local(2026, 12, 16, 12, 0, 0) do
      5.times do |i|
        @restaurant.menu_imports.create!(status: "draft", created_at: Time.current - (i + 1).minutes,
                                         updated_at: Time.current - (i + 1).minutes)
      end

      refused = reserve_pending(now: Time.current)

      assert refused.rate_limited?
      assert_equal :hourly, refused.reason
      assert_equal 5, refused.count
      # Le plus ancien (il y a 5 min) sort de la fenêtre dans 55 min.
      assert_equal 55.minutes.to_i, refused.retry_after
      assert_equal 5, @restaurant.menu_imports.count
    end
  end

  test "un import plus ancien que 60 min ne compte plus dans le quota" do
    travel_to Time.zone.local(2026, 12, 16, 12, 0, 0) do
      5.times do |i|
        @restaurant.menu_imports.create!(status: "draft", created_at: Time.current - 61.minutes - i.minutes,
                                         updated_at: Time.current - 61.minutes - i.minutes)
      end

      result = reserve_pending(now: Time.current)

      assert result.allowed?
      assert_equal 6, @restaurant.menu_imports.count
    end
  end

  test "isolation : le quota d'un restaurant ne compte pas celui d'un autre" do
    other = Restaurant.create!(name: "Autre Resto", slug: "autre-resto-limiter")
    5.times { |i| @restaurant.menu_imports.create!(status: "draft", created_at: Time.current - (i + 1).minutes) }

    assert limiter(@restaurant).reserve(now: Time.current) { @restaurant.menu_imports.create!(status: "draft") }.rate_limited?
    assert limiter(other).reserve(now: Time.current) { other.menu_imports.create!(status: "pending") }.allowed?
  end

  test "journalise allowed et rejected (raison, clé hachée, aucune PII)" do
    travel_to Time.zone.local(2026, 12, 16, 12, 0, 0) do
      logs = capture_rate_limit_logs do
        reserve_pending
        reserve_pending
        reserve_pending
      end

      allowed = logs.select { |entry| entry["event"] == "rate_limit.allowed" }
      rejected = logs.find { |entry| entry["event"] == "rate_limit.rejected" }
      assert_equal 2, allowed.size
      assert rejected
      assert_equal "menu_import", rejected["policy"]
      assert_equal "in_flight", rejected["reason"]
      assert_equal RateLimit::Log.key_hash(@restaurant.id), rejected["key_hash"]
      refute rejected.key?("key"), "la clé brute ne doit jamais être journalisée"
    end
  end

  test "panne DB pendant la vérification ⇒ fail_closed journalisé, aucun import créé" do
    original = RateLimit::MenuImportLimiter.instance_method(:evaluate)
    RateLimit::MenuImportLimiter.define_method(:evaluate) { |now:| raise ActiveRecord::ConnectionNotEstablished, "panne" }

    logs = capture_rate_limit_logs do
      assert_no_difference "MenuImport.count" do
        result = limiter.reserve { @restaurant.menu_imports.create!(status: "pending") }
        assert result.fail_closed?
        assert_equal @policy.within, result.retry_after
      end
    end

    entry = logs.find { |log| log["event"] == "rate_limit.store_unavailable" }
    assert entry
    assert_equal "menu_import", entry["policy"]
    assert_equal "fail_closed", entry["decision"]
    assert_equal "ActiveRecord::ConnectionNotEstablished", entry["error_class"]
  ensure
    RateLimit::MenuImportLimiter.define_method(:evaluate, original) if original
  end
end
