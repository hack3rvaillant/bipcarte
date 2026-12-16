require "test_helper"

# T2 — login admin durci (COM-123, spec docs/architecture/spec-rate-limiting.md
# §3 et §5 points 1–4 et 6) :
# - compteur IP 10 POST / 3 min / IP (succès inclus, inchangé) en :fail_closed ;
# - compteur compte 5 échecs / 15 min par email normalisé (clé hachée), seul un
#   échec l'incrémente, un succès ne consomme pas et remet à zéro ;
# - 429 générique identique pour un email existant et un email inconnu ;
# - store indisponible ⇒ 503 journalisé, sans authentification silencieuse.
class AdminLoginRateLimitTest < ActionDispatch::IntegrationTest
  # Store dont seules les incrémentations du compteur compte échouent (nil),
  # pour isoler la panne du compteur compte sans que le compteur IP (qui passe
  # en premier) ne réponde 503.
  class AccountFailingStore
    def initialize(backing, prefix:, mode:)
      @backing = backing
      @prefix = prefix
      @mode = mode
    end

    def increment(key, amount = 1, **options)
      return failing if key.to_s.start_with?(@prefix)

      @backing.increment(key, amount, **options)
    end

    def read(key)
      raise IOError, "lecture impossible" if @mode == :exception && key.to_s.start_with?(@prefix)

      @backing.read(key)
    end

    def write(key, value, **options)
      @backing.write(key, value, **options)
    end

    def delete(key)
      @backing.delete(key)
    end

    private
      def failing
        raise IOError, "écriture impossible" if @mode == :exception

        nil
      end
  end

  def ip_policy
    RateLimit::Policies.fetch(:admin_login_ip)
  end

  def account_policy
    RateLimit::Policies.fetch(:admin_login_account)
  end

  def post_login(email:, password: "mauvais-password", ip: "198.51.100.10")
    post admin_login_path,
      params: { email_address: email, password: password },
      env: { "REMOTE_ADDR" => ip }
  end

  def with_cache(store)
    original = Rails.cache
    Rails.cache = store
    yield
  ensure
    Rails.cache = original
  end

  def strip_random_meta(body)
    body.gsub(/<meta name="(?:csrf-token|csrf-param|csp-nonce)"[^>]*>/, "")
  end

  test "le registre déclare le compteur compte : 5 échecs / 15 min, cache, fail-closed, clé email" do
    policy = account_policy

    assert_equal 5, policy.to
    assert_equal 900, policy.within
    assert_equal :cache, policy.storage
    assert_equal :email_hash, policy.key
    assert_equal :fail_closed, policy.fail_mode
    assert_equal :html_429, policy.response
  end

  test "IP : 10 POST admis, le 11e répond 429 + Retry-After, aucune session au-delà du seuil" do
    ip_policy.to.times do |i|
      post_login(email: "inconnu#{i}@bipcarte.fr", ip: "203.0.113.1")
      assert_response :unprocessable_entity
    end

    assert_no_difference("Session.count") do
      post_login(email: users(:admin).email_address, password: "password123", ip: "203.0.113.1")
    end

    assert_response :too_many_requests
    assert_retry_after_header(within: ip_policy.within)
    get "/admin"
    assert_redirected_to "/admin/login"
  end

  test "compte : 5 échecs admis, le 6e POST répond 429 + Retry-After sans nouvelle authentification" do
    account_policy.to.times do
      post_login(email: "cible@bipcarte.fr", ip: "203.0.113.2")
      assert_response :unprocessable_entity
    end

    assert_no_difference("Session.count") do
      post_login(email: "cible@bipcarte.fr", password: "password123", ip: "203.0.113.2")
    end

    assert_response :too_many_requests
    assert_retry_after_header(within: account_policy.within)
    assert_select "h1", "Trop de tentatives"
    assert_select "main.admin-login section.login-card"
    assert_select "div[role='alert'].bg-danger-soft",
      text: /Trop de tentatives de connexion\. Réessayez dans quelques minutes\./
    assert_select "a[href='#{admin_login_path}']", text: "Réessayer la connexion"
    assert_no_match "3 minutes", response.body
  end

  test "isolation IP : deux IP distinctes ont des compteurs indépendants" do
    ip_policy.to.times { |i| post_login(email: "isola#{i}@bipcarte.fr", ip: "203.0.113.3") }
    post_login(email: "isola10@bipcarte.fr", ip: "203.0.113.3")
    assert_response :too_many_requests

    post_login(email: "isola11@bipcarte.fr", ip: "203.0.113.4")
    assert_response :unprocessable_entity
  end

  test "isolation compte : deux emails distincts ont des compteurs d'échecs indépendants" do
    account_policy.to.times { post_login(email: "compte-a@bipcarte.fr", ip: "203.0.113.5") }
    post_login(email: "compte-a@bipcarte.fr", ip: "203.0.113.5")
    assert_response :too_many_requests

    post_login(email: "compte-b@bipcarte.fr", ip: "203.0.113.5")
    assert_response :unprocessable_entity
  end

  test "le compteur compte normalise l'email (strip.downcase)" do
    account_policy.to.times do |i|
      email = i.even? ? "  Compte@Bipcarte.FR " : "compte@bipcarte.fr"
      post_login(email: email, ip: "203.0.113.6")
    end

    post_login(email: "compte@bipcarte.fr", ip: "203.0.113.6")
    assert_response :too_many_requests
  end

  test "expiration de fenêtre IP : compteur remis à zéro après 3 minutes" do
    ip_policy.to.times { |i| post_login(email: "exp-ip#{i}@bipcarte.fr", ip: "203.0.113.7") }
    post_login(email: "exp-ip10@bipcarte.fr", ip: "203.0.113.7")
    assert_response :too_many_requests

    travel ip_policy.within + 1 do
      post_login(email: "exp-ip11@bipcarte.fr", ip: "203.0.113.7")
      assert_response :unprocessable_entity
    end
  end

  test "expiration de fenêtre compte : compteur remis à zéro après 15 minutes" do
    account_policy.to.times { post_login(email: "exp-compte@bipcarte.fr", ip: "203.0.113.8") }
    post_login(email: "exp-compte@bipcarte.fr", ip: "203.0.113.8")
    assert_response :too_many_requests

    travel account_policy.within + 1 do
      post_login(email: "exp-compte@bipcarte.fr", ip: "203.0.113.8")
      assert_response :unprocessable_entity
    end
  end

  test "un échec alimente les deux compteurs (IP et compte)" do
    account_policy.to.times { post_login(email: "double@bipcarte.fr", ip: "203.0.113.9") }
    post_login(email: "double@bipcarte.fr", ip: "203.0.113.9")
    assert_response :too_many_requests

    ip_count = Rails.cache.read("rate_limit:admin_login_ip:#{RateLimit::Log.key_hash('203.0.113.9')}")
    account_count = Rails.cache.read(
      "rate_limit:admin_login_account:#{RateLimit::Log.key_hash('double@bipcarte.fr')}"
    )

    assert_equal 6, ip_count
    assert_equal 5, account_count
  end

  test "un succès ne consomme pas le compteur compte et le remet à zéro" do
    admin_email = users(:admin).email_address
    (account_policy.to - 1).times { post_login(email: admin_email, ip: "203.0.113.10") }

    assert_difference("Session.count", 1) do
      post_login(email: admin_email, password: "password123", ip: "203.0.113.11")
    end
    assert_response :redirect

    account_policy.to.times do
      post_login(email: admin_email, ip: "203.0.113.11")
      assert_response :unprocessable_entity
    end

    post_login(email: admin_email, ip: "203.0.113.11")
    assert_response :too_many_requests
  end

  test "le compteur IP reste sur tous les POST, succès inclus" do
    admin_email = users(:admin).email_address
    5.times { |i| post_login(email: "ip-total#{i}@bipcarte.fr", ip: "203.0.113.12") }

    assert_difference("Session.count", 1) do
      post_login(email: admin_email, password: "password123", ip: "203.0.113.12")
    end

    4.times { |i| post_login(email: "ip-total-b#{i}@bipcarte.fr", ip: "203.0.113.12") }

    assert_no_difference("Session.count") do
      post_login(email: admin_email, password: "password123", ip: "203.0.113.12")
    end

    assert_response :too_many_requests
    assert_retry_after_header(within: ip_policy.within)
  end

  test "429 compte générique et identique pour un email existant et un email inconnu" do
    existing_email = users(:admin).email_address
    unknown_email = "personne-inconnue@bipcarte.fr"

    travel_to Time.current do
      account_policy.to.times { post_login(email: existing_email, ip: "203.0.113.13") }
      account_policy.to.times { post_login(email: unknown_email, ip: "203.0.113.14") }

      post_login(email: existing_email, password: "password123", ip: "203.0.113.13")
      assert_response :too_many_requests
      existing_status = response.status
      existing_body = strip_random_meta(response.body)
      existing_retry_after = assert_retry_after_header(within: account_policy.within)

      post_login(email: unknown_email, password: "password123", ip: "203.0.113.14")
      assert_response :too_many_requests
      assert_equal existing_status, response.status
      assert_equal existing_body, strip_random_meta(response.body)
      assert_equal existing_retry_after, assert_retry_after_header(within: account_policy.within)
    end
  end

  test "les logs du refus compte sont structurés sans email en clair (clé hachée)" do
    account_policy.to.times { post_login(email: "secret@bipcarte.fr", ip: "203.0.113.15") }

    logs = capture_rate_limit_logs { post_login(email: "secret@bipcarte.fr", ip: "203.0.113.15") }

    assert_response :too_many_requests
    rejected = logs.find { |entry| entry["event"] == "rate_limit.rejected" }
    assert rejected, "log rate_limit.rejected attendu"
    assert_equal "admin_login_account", rejected["policy"]
    assert_equal account_policy.to, rejected["to"]
    assert_equal account_policy.within, rejected["within"]
    assert_match(/\A[0-9a-f]{16}\z/, rejected["key_hash"])
    assert_not_includes logs.to_json, "secret@bipcarte.fr"
  end

  test "panne du store compte (increment nil) : 503 fail-closed journalisé, sans session" do
    failing_store = AccountFailingStore.new(ActiveSupport::Cache::MemoryStore.new,
      prefix: "rate_limit:admin_login_account:", mode: :nil)

    logs = capture_rate_limit_logs do
      with_cache(failing_store) do
        assert_no_difference("Session.count") do
          post_login(email: "panne@bipcarte.fr", ip: "203.0.113.16")
        end
      end
    end

    assert_response :service_unavailable
    assert_retry_after_header(within: account_policy.within)
    entry = logs.find { |log| log["event"] == "rate_limit.store_unavailable" }
    assert entry, "log rate_limit.store_unavailable attendu"
    assert_equal "admin_login_account", entry["policy"]
    assert_equal "fail_closed", entry["decision"]
    assert_not_includes logs.to_json, "panne@bipcarte.fr"
    assert_not_includes logs.to_json, "203.0.113.16"
  end

  test "panne du store compte (exception) : 503 fail-closed journalisé avec la classe d'erreur" do
    failing_store = AccountFailingStore.new(ActiveSupport::Cache::MemoryStore.new,
      prefix: "rate_limit:admin_login_account:", mode: :exception)

    logs = capture_rate_limit_logs do
      with_cache(failing_store) do
        assert_no_difference("Session.count") do
          post_login(email: "panne-exception@bipcarte.fr", ip: "203.0.113.17")
        end
      end
    end

    assert_response :service_unavailable
    assert_retry_after_header(within: account_policy.within)
    entry = logs.find { |log| log["event"] == "rate_limit.store_unavailable" }
    assert entry
    assert_equal "admin_login_account", entry["policy"]
    assert_equal "fail_closed", entry["decision"]
    assert_equal "IOError", entry["error_class"]
    assert_not_includes logs.to_json, "panne-exception@bipcarte.fr"
  end

  test "panne du store compte en lecture (exception) : 503 avant toute authentification" do
    failing_store = AccountFailingStore.new(ActiveSupport::Cache::MemoryStore.new,
      prefix: "rate_limit:admin_login_account:", mode: :exception)

    logs = capture_rate_limit_logs do
      with_cache(failing_store) do
        # Identifiants valides : si l'authentification était tentée malgré la
        # panne du store, une session serait créée.
        assert_no_difference("Session.count") do
          post_login(email: users(:admin).email_address, password: "password123", ip: "203.0.113.18")
        end
      end
    end

    assert_response :service_unavailable
    entry = logs.find { |log| log["event"] == "rate_limit.store_unavailable" }
    assert entry
    assert_equal "admin_login_account", entry["policy"]
    assert_equal "fail_closed", entry["decision"]
  end

  test "panne du store IP (increment nil) : 503 fail-closed, aucune session créée" do
    logs = capture_rate_limit_logs do
      with_unavailable_cache_store do
        # Identifiants valides : aucune authentification ne doit être tentée.
        assert_no_difference("Session.count") do
          post_login(email: users(:admin).email_address, password: "password123", ip: "203.0.113.19")
        end
      end
    end

    assert_response :service_unavailable
    assert_retry_after_header(within: ip_policy.within)
    entry = logs.find { |log| log["event"] == "rate_limit.store_unavailable" }
    assert entry
    assert_equal "admin_login_ip", entry["policy"]
  end
end
