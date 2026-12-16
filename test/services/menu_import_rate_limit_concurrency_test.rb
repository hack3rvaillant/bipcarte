require "test_helper"

# Backpressure (spec rate limiting §5 point 5, T3 / COM-124) : le plafond de
# 2 imports `pending`/`processing` simultanés par restaurant doit tenir en
# multi-process. Le verrou de ligne sur le restaurant (SELECT ... FOR UPDATE)
# sérialise le contrôle des quotas et la création de l'import.
class MenuImportRateLimitConcurrencyTest < ActiveSupport::TestCase
  # Ces threads ont besoin de vraies transactions indépendantes (pas de
  # transaction de test englobante qui masquerait les commits des autres).
  self.use_transactional_tests = false

  # Pas de fixtures : chaque test crée et supprime ses propres restaurants.
  def setup_fixtures; end
  def teardown_fixtures; end

  setup do
    @slug = "menu-import-concurrency-#{SecureRandom.hex(4)}"
    @restaurant = Restaurant.create!(name: "Concurrence Import", slug: @slug)
  end

  teardown do
    Restaurant.find_by(slug: @slug)&.destroy!
  end

  def create_pending_via_limiter(restaurant, barrier: nil)
    ActiveRecord::Base.connection_pool.with_connection do
      fresh = Restaurant.find(restaurant.id)
      barrier&.pop
      RateLimit::MenuImportLimiter.new(fresh).reserve do
        fresh.menu_imports.create!(status: "pending")
      end
    end
  end

  test "rafale concurrente : jamais plus de 2 imports pending/processing simultanés (3 tours)" do
    3.times do |round|
      restaurant = Restaurant.create!(name: "Concurrence Import #{round}", slug: "#{@slug}-#{round}")
      go = Queue.new
      results = Array.new(4)

      threads = 4.times.map do |index|
        Thread.new do
          ActiveRecord::Base.connection_pool.with_connection do
            fresh = Restaurant.find(restaurant.id)
            go.pop
            results[index] = RateLimit::MenuImportLimiter.new(fresh).reserve do
              fresh.menu_imports.create!(status: "pending")
            end
          end
        end
      end

      4.times { go << :go }
      threads.each(&:join)

      allowed = results.count(&:allowed?)
      refused = results.count(&:rate_limited?)
      assert_equal 2, allowed, "tour #{round} : #{allowed} imports admis au lieu de 2"
      assert_equal 2, refused, "tour #{round} : #{refused} refusés au lieu de 2"
      assert_operator restaurant.menu_imports.where(status: %w[pending processing]).count, :<=, 2
      assert_equal 2, restaurant.menu_imports.where(status: %w[pending processing]).count
    ensure
      restaurant&.destroy!
    end
  end

  test "le concurrent bloqué sur le verrou restaurant voit les imports commités et est refusé" do
    inserted = Queue.new
    release = Queue.new
    contender_pid = Queue.new

    holder = Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do
        MenuImport.transaction do
          locked = Restaurant.find(@restaurant.id)
          locked.lock!
          locked.menu_imports.create!(status: "pending")
          locked.menu_imports.create!(status: "processing")
          inserted << :done
          release.pop
        end
      end
    end

    inserted.pop

    contender = Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do |connection|
        contender_pid << connection.select_value("SELECT pg_backend_pid()")
        fresh = Restaurant.find(@restaurant.id)
        RateLimit::MenuImportLimiter.new(fresh).reserve do
          fresh.menu_imports.create!(status: "pending")
        end
      end
    end

    wait_until_blocked(contender_pid.pop)
    release << :go
    holder.join
    result = contender.value

    assert result.rate_limited?, "attendu un refus in_flight, obtenu : #{result.decision.inspect}"
    assert_equal :in_flight, result.reason
    assert_equal 2, @restaurant.menu_imports.where(status: %w[pending processing]).count
  end

  private

    def wait_until_blocked(backend_pid, timeout: 5)
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + timeout
      loop do
        # uncached : sans cela le query cache de Rails sert indéfiniment le premier 0.
        blocked = ActiveRecord::Base.uncached do
          ActiveRecord::Base.connection.select_value(
            ActiveRecord::Base.sanitize_sql_array(
              [ "SELECT count(*) FROM pg_locks WHERE NOT granted AND pid = ?", backend_pid ]
            )
          ).to_i
        end
        return true if blocked.positive?
        return false if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

        sleep 0.02
      end
    end
end
