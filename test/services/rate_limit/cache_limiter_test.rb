require "test_helper"

class RateLimitCacheLimiterTest < ActiveSupport::TestCase
  setup do
    @store = ActiveSupport::Cache::MemoryStore.new
  end

  def limiter(policy_name, key: "10.0.0.1", store: @store)
    RateLimit::CacheLimiter.new(RateLimit::Policies.fetch(policy_name), key: key, store: store)
  end

  test "seuil nominal : N requêtes admises, la (N+1)e est rate_limited avec Retry-After" do
    RateLimit::Policies.fetch(:demo_request_ip).to.times do
      result = limiter(:demo_request_ip).check
      assert_equal :allowed, result.decision
      assert result.allowed?
    end

    result = limiter(:demo_request_ip).check
    assert_equal :rate_limited, result.decision
    assert result.rate_limited?
    assert_operator result.retry_after, :>=, 1
    assert_operator result.retry_after, :<=, 600
  end

  test "la fenêtre est fixe et le compteur repart après within" do
    policy = RateLimit::Policies.fetch(:admin_login_ip)
    policy.to.times { limiter(:admin_login_ip).check }
    assert_equal :rate_limited, limiter(:admin_login_ip).check.decision

    travel policy.within + 1.second do
      assert_equal :allowed, limiter(:admin_login_ip).check.decision
    end
  end

  test "isolation par clé : une autre IP conserve son propre compteur" do
    RateLimit::Policies.fetch(:demo_request_ip).to.times { limiter(:demo_request_ip, key: "10.0.0.1").check }
    assert_equal :rate_limited, limiter(:demo_request_ip, key: "10.0.0.1").check.decision

    assert_equal :allowed, limiter(:demo_request_ip, key: "10.0.0.2").check.decision
  end

  test "Retry-After est cohérent avec la fenêtre et décroît avec le temps" do
    policy = RateLimit::Policies.fetch(:admin_login_ip)
    limiter(:admin_login_ip).check
    first = travel_to(Time.current + 10.seconds) { limiter(:admin_login_ip).check }
    assert_includes 169..171, first.retry_after

    later = travel_to(Time.current + 40.seconds) { limiter(:admin_login_ip).check }
    assert_includes 139..141, later.retry_after
    assert_operator later.retry_after, :<, first.retry_after
  end

  test "un refus journalise rate_limit.rejected avec clé hachée, jamais l'IP en clair" do
    RateLimit::Policies.fetch(:demo_request_ip).to.times { limiter(:demo_request_ip, key: "192.168.1.42").check }

    logs = capture_rate_limit_logs { limiter(:demo_request_ip, key: "192.168.1.42").check }

    rejected = logs.find { |entry| entry["event"] == "rate_limit.rejected" }
    assert rejected, "log rate_limit.rejected attendu : #{logs.inspect}"
    assert_equal "demo_request_ip", rejected["policy"]
    assert_equal 5, rejected["to"]
    assert_equal 600, rejected["within"]
    assert_equal 6, rejected["count"]
    assert_equal "rate_limited", rejected["decision"]
    assert_operator rejected["retry_after"], :>=, 1
    assert_match(/\A[0-9a-f]{16}\z/, rejected["key_hash"])
    assert_not_equal "192.168.1.42", rejected["key_hash"]
    assert_not_includes logs.to_json, "192.168.1.42"
  end

  test "politique fail_closed : store nil ⇒ décision fail_closed et log rate_limit.store_unavailable" do
    nil_store = Object.new
    nil_store.define_singleton_method(:increment) { |*, **| nil }

    logs = capture_rate_limit_logs do
      result = limiter(:admin_login_ip, store: nil_store).check
      assert_equal :fail_closed, result.decision
      assert result.fail_closed?
      assert_not result.allowed?
      assert_equal 180, result.retry_after
    end

    entry = logs.find { |log| log["event"] == "rate_limit.store_unavailable" }
    assert entry, "log rate_limit.store_unavailable attendu"
    assert_equal "admin_login_ip", entry["policy"]
    assert_equal "fail_closed", entry["decision"]
    assert_equal "fail_closed", entry["fail_mode"]
  end

  test "politique fail_open : store nil ⇒ fail_open (requête autorisée) et log rate_limit.store_unavailable" do
    nil_store = Object.new
    nil_store.define_singleton_method(:increment) { |*, **| nil }

    logs = capture_rate_limit_logs do
      result = limiter(:demo_request_ip, store: nil_store).check
      assert_equal :fail_open, result.decision
      assert result.allowed?
      assert_not result.rate_limited?
    end

    entry = logs.find { |log| log["event"] == "rate_limit.store_unavailable" }
    assert entry
    assert_equal "demo_request_ip", entry["policy"]
    assert_equal "fail_open", entry["decision"]
  end

  test "une exception du store est traitée comme une indisponibilité et journalisée avec sa classe" do
    failing_store = Object.new
    failing_store.define_singleton_method(:increment) { |*, **| raise IOError, "connexion perdue" }

    logs = capture_rate_limit_logs do
      assert_equal :fail_closed, limiter(:admin_login_ip, store: failing_store).check.decision
    end

    entry = logs.find { |log| log["event"] == "rate_limit.store_unavailable" }
    assert_equal "IOError", entry["error_class"]
    assert_not_includes logs.to_json, "connexion perdue"
  end

  test "le hachage des clés ne révèle ni email ni jeton brut" do
    email_hash = RateLimit::Log.key_hash("gerant@bipcarte.fr")
    token_hash = RateLimit::Log.key_hash("token-table-secret")

    assert_match(/\A[0-9a-f]{16}\z/, email_hash)
    assert_match(/\A[0-9a-f]{16}\z/, token_hash)
    assert_equal email_hash, RateLimit::Log.key_hash("gerant@bipcarte.fr")
    assert_not_includes [ email_hash, token_hash ], "gerant@bipcarte.fr"
    assert_not_includes [ email_hash, token_hash ], "token-table-secret"
  end

  test "reset_at disparu en cours de fenêtre : réécrit, Retry-After continue de décroître" do
    limiter(:admin_login_ip).check
    reset_key = "rate_limit:admin_login_ip:#{RateLimit::Log.key_hash('10.0.0.1')}:reset_at"
    @store.delete(reset_key)

    after_eviction = limiter(:admin_login_ip).check
    assert_equal :allowed, after_eviction.decision
    assert_includes 179..180, after_eviction.retry_after
    assert @store.read(reset_key), "le reset_at doit être réécrit quand il a disparu"

    later = travel_to(Time.current + 10.seconds) { limiter(:admin_login_ip).check }
    assert_includes 169..171, later.retry_after
    assert_operator later.retry_after, :<, after_eviction.retry_after
  end

  test "un reset_at résiduel est remplacé quand un nouveau compteur démarre (count == 1)" do
    reset_key = "rate_limit:admin_login_ip:#{RateLimit::Log.key_hash('10.0.0.1')}:reset_at"
    @store.write(reset_key, (Time.current + 300).to_f, expires_in: 1.hour)

    first = limiter(:admin_login_ip).check

    assert_equal :allowed, first.decision
    assert_includes 179..180, first.retry_after
  end

  test "peek contrôle le seuil sans incrémenter le compteur" do
    3.times { limiter(:admin_login_account, key: "compte@bipcarte.fr").peek }

    assert_nil @store.read("rate_limit:admin_login_account:#{RateLimit::Log.key_hash('compte@bipcarte.fr')}")

    result = limiter(:admin_login_account, key: "compte@bipcarte.fr").peek
    assert_equal :allowed, result.decision
    assert_equal 0, result.count
  end

  test "record_event incrémente puis peek refuse au-delà du seuil compte avec Retry-After" do
    policy = RateLimit::Policies.fetch(:admin_login_account)
    policy.to.times { assert_equal :allowed, limiter(:admin_login_account, key: "compte@bipcarte.fr").record_event.decision }

    result = limiter(:admin_login_account, key: "compte@bipcarte.fr").peek
    assert_equal :rate_limited, result.decision
    assert_includes 899..900, result.retry_after
  end

  test "reset remet le compteur et le reset_at à zéro" do
    key = "compte@bipcarte.fr"
    limiter(:admin_login_account, key: key).record_event
    limiter(:admin_login_account, key: key).record_event

    limiter(:admin_login_account, key: key).reset

    assert_nil @store.read("rate_limit:admin_login_account:#{RateLimit::Log.key_hash(key)}")
    assert_nil @store.read("rate_limit:admin_login_account:#{RateLimit::Log.key_hash(key)}:reset_at")
    assert_equal 0, limiter(:admin_login_account, key: key).peek.count
  end

  test "peek fail_closed : une lecture en exception est traitée comme store indisponible" do
    failing_store = Object.new
    failing_store.define_singleton_method(:read) { |*| raise IOError, "store down" }

    logs = capture_rate_limit_logs do
      result = limiter(:admin_login_account, key: "compte@bipcarte.fr", store: failing_store).peek
      assert_equal :fail_closed, result.decision
      assert_equal 900, result.retry_after
    end

    entry = logs.find { |log| log["event"] == "rate_limit.store_unavailable" }
    assert entry
    assert_equal "admin_login_account", entry["policy"]
    assert_equal "fail_closed", entry["decision"]
    assert_equal "IOError", entry["error_class"]
  end

  test "record_event fail_closed : un increment nil est traité comme store indisponible" do
    nil_store = Object.new
    nil_store.define_singleton_method(:increment) { |*, **| nil }

    logs = capture_rate_limit_logs do
      result = limiter(:admin_login_account, key: "compte@bipcarte.fr", store: nil_store).record_event
      assert_equal :fail_closed, result.decision
    end

    entry = logs.find { |log| log["event"] == "rate_limit.store_unavailable" }
    assert entry
    assert_equal "admin_login_account", entry["policy"]
  end

  test "refuse une politique qui n'est pas stockée en cache" do
    assert_raises(ArgumentError) do
      RateLimit::CacheLimiter.new(RateLimit::Policies.fetch(:customer_order), key: "1", store: @store)
    end
  end
end
