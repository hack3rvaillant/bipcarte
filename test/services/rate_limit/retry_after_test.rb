require "test_helper"

class RateLimitRetryAfterTest < ActiveSupport::TestCase
  test "compute renvoie un entier de secondes restantes, arrondi au supérieur" do
    now = Time.zone.parse("2026-12-15 12:00:00")

    assert_equal 4, RateLimit::RetryAfter.compute(now + 3.2.seconds, now: now, within: 5)
    assert_equal 5, RateLimit::RetryAfter.compute(now + 5.seconds, now: now, within: 5)
  end

  test "compute est toujours >= 1, même fenêtre expirée ou presque" do
    now = Time.zone.parse("2026-12-15 12:00:00")

    assert_equal 1, RateLimit::RetryAfter.compute(now - 2.seconds, now: now, within: 5)
    assert_equal 1, RateLimit::RetryAfter.compute(now + 0.01.seconds, now: now, within: 5)
  end

  test "compute est borné par la fenêtre within" do
    now = Time.zone.parse("2026-12-15 12:00:00")

    assert_equal 60, RateLimit::RetryAfter.compute(now + 999.seconds, now: now, within: 60)
  end

  test "from_within renvoie la fenêtre en secondes, au minimum 1" do
    assert_equal 180, RateLimit::RetryAfter.from_within(180)
    assert_equal 1, RateLimit::RetryAfter.from_within(0)
  end
end
