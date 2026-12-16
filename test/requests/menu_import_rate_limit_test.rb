require "test_helper"

# Matrice §5 de la spec rate limiting pour l'import de carte (T3 / COM-124) :
# quota 5 imports / 60 min / restaurant + au plus 2 imports pending/processing
# simultanés, refus avant validation/attachement/enqueue, 429 HTML +
# Retry-After, isolation par restaurant, fail-closed 503 en cas de panne DB.
class MenuImportRateLimitTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  POLICY = RateLimit::Policies.fetch(:menu_import)

  setup do
    @restaurant = restaurants(:bipcarte)
  end

  def upload(path, content_type:, filename: File.basename(path))
    Rack::Test::UploadedFile.new(path, content_type, original_filename: filename)
  end

  def jpeg_upload
    upload(file_fixture("plat.jpg"), content_type: "image/jpeg", filename: "carte.jpg")
  end

  def txt_upload
    upload(file_fixture("plat.txt"), content_type: "text/plain", filename: "carte.txt")
  end

  def draft_at(created_at, restaurant: @restaurant, status: "draft")
    restaurant.menu_imports.create!(status: status, created_at: created_at, updated_at: created_at)
  end

  def pending_at(created_at, restaurant: @restaurant, status: "pending")
    restaurant.menu_imports.create!(status: status, created_at: created_at, updated_at: created_at)
  end

  test "5 imports admis sur 60 min, le 6e renvoie 429 HTML + Retry-After sans créer d'import ni enfiler de job" do
    travel_to Time.zone.local(2026, 12, 16, 12, 0, 0) do
      now = Time.current
      4.times { |i| draft_at(now - (50 - i * 10).minutes) }
      sign_in_as

      assert_difference -> { @restaurant.menu_imports.count } => 1 do
        assert_enqueued_with(job: MenuImportJob) do
          post admin_menu_imports_path, params: { file: jpeg_upload }
        end
      end
      assert_redirected_to admin_menu_import_path(@restaurant.menu_imports.recent.first)

      create = @restaurant.menu_imports.recent.first
      logs = capture_rate_limit_logs do
        assert_no_difference [ "MenuImport.count", "ActiveStorage::Blob.count", "ActiveStorage::Attachment.count" ] do
          assert_no_enqueued_jobs only: MenuImportJob do
            post admin_menu_imports_path, params: { file: jpeg_upload }
          end
        end
      end

      assert_response :too_many_requests
      seconds = assert_retry_after_header(within: POLICY.within)
      # Le plus ancien import compté a 50 min : le créneau se libère dans ~10 min.
      assert_equal 600, seconds
      assert_select "[role=alert]", text: /5 analyses de carte dans la dernière heure/

      rejected = logs.find { |entry| entry["event"] == "rate_limit.rejected" }
      assert rejected, "log rate_limit.rejected attendu"
      assert_equal "menu_import", rejected["policy"]
      assert_equal "hourly", rejected["reason"]
      assert_equal 5, rejected["count"]
      assert_equal 5, rejected["to"]
      assert_equal 3600, rejected["within"]
      assert_match(/\A[0-9a-f]{16}\z/, rejected["key_hash"])
      assert_equal RateLimit::Log.key_hash(@restaurant.id), rejected["key_hash"]
      refute rejected.key?("key"), "la clé brute ne doit jamais être journalisée"

      assert create.reload.pending?
    end
  end

  test "2 imports pending/processing bloquent le 3e même si le quota horaire n'est pas atteint" do
    pending_at(5.minutes.ago, status: "pending")
    pending_at(4.minutes.ago, status: "processing")
    sign_in_as

    logs = capture_rate_limit_logs do
      assert_no_difference [ "MenuImport.count", "ActiveStorage::Blob.count", "ActiveStorage::Attachment.count" ] do
        assert_no_enqueued_jobs only: MenuImportJob do
          post admin_menu_imports_path, params: { file: jpeg_upload }
        end
      end
    end

    assert_response :too_many_requests
    assert_retry_after_header(within: POLICY.within)
    assert_select "[role=alert]", text: /Deux analyses de carte sont déjà en cours/

    rejected = logs.find { |entry| entry["event"] == "rate_limit.rejected" }
    assert_equal "menu_import", rejected["policy"]
    assert_equal "in_flight", rejected["reason"]
    assert_equal 2, rejected["count"]
  end

  test "un import terminé (done ou failed) libère un slot" do
    pending_at(10.minutes.ago, status: "pending")
    failed_import = pending_at(9.minutes.ago, status: "processing")
    failed_import.update!(status: "failed")
    sign_in_as

    assert_difference -> { @restaurant.menu_imports.count } => 1 do
      assert_enqueued_with(job: MenuImportJob) do
        post admin_menu_imports_path, params: { file: jpeg_upload }
      end
    end
    assert_redirected_to admin_menu_import_path(@restaurant.menu_imports.recent.first)
  end

  test "la vérification du quota précède MenuImportFileValidator : fichier invalide ⇒ 429, pas 422" do
    pending_at(5.minutes.ago, status: "pending")
    pending_at(4.minutes.ago, status: "pending")
    sign_in_as

    assert_no_difference [ "MenuImport.count", "ActiveStorage::Blob.count" ] do
      assert_no_enqueued_jobs only: MenuImportJob do
        post admin_menu_imports_path, params: { file: txt_upload }
      end
    end

    assert_response :too_many_requests
    assert_select "[role=alert]", text: /Deux analyses de carte sont déjà en cours/
  end

  test "isolation par restaurant : le quota d'un restaurant ne bloque pas l'autre" do
    other = Restaurant.create!(name: "Autre Resto", slug: "autre-resto-import")
    other_user = User.create!(restaurant: other, email_address: "autre-import@example.com", password: "password123")

    5.times { |i| draft_at(Time.current - (i + 1).minutes) }
    sign_in_as
    post admin_menu_imports_path, params: { file: jpeg_upload }
    assert_response :too_many_requests

    sign_in_as(other_user, password: "password123")
    assert_difference -> { other.menu_imports.count } => 1 do
      assert_enqueued_with(job: MenuImportJob) do
        post admin_menu_imports_path, params: { file: jpeg_upload }
      end
    end
    assert_redirected_to admin_menu_import_path(other.menu_imports.recent.first)
  end

  test "expiration de la fenêtre : après 60 min, un nouvel import est admis" do
    travel_to Time.zone.local(2026, 12, 16, 12, 0, 0) do
      5.times { |i| draft_at(Time.current - (i + 1).minutes) }
      sign_in_as
      post admin_menu_imports_path, params: { file: jpeg_upload }
      assert_response :too_many_requests

      travel 60.minutes + 2.seconds

      assert_difference -> { @restaurant.menu_imports.count } => 1 do
        assert_enqueued_with(job: MenuImportJob) do
          post admin_menu_imports_path, params: { file: jpeg_upload }
        end
      end
      assert_redirected_to admin_menu_import_path(@restaurant.menu_imports.recent.first)
    end
  end

  test "panne DB simulée pendant la vérification ⇒ 503 fail-closed, sans import ni job enfilé" do
    sign_in_as
    original = RateLimit::MenuImportLimiter.instance_method(:evaluate)
    RateLimit::MenuImportLimiter.define_method(:evaluate) { |now:| raise ActiveRecord::StatementInvalid, "panne simulée" }

    logs = capture_rate_limit_logs do
      assert_no_difference [ "MenuImport.count", "ActiveStorage::Blob.count" ] do
        assert_no_enqueued_jobs only: MenuImportJob do
          post admin_menu_imports_path, params: { file: jpeg_upload }
        end
      end
    end

    assert_response :service_unavailable
    assert_match(/\A<!DOCTYPE html>/i, response.body)
    assert_select "html[lang='fr-FR']"
    assert_includes response.body, "Le service est momentanément indisponible."

    entry = logs.find { |log| log["event"] == "rate_limit.store_unavailable" }
    assert entry, "log rate_limit.store_unavailable attendu"
    assert_equal "menu_import", entry["policy"]
    assert_equal "fail_closed", entry["decision"]
    assert_equal "ActiveRecord::StatementInvalid", entry["error_class"]
  ensure
    RateLimit::MenuImportLimiter.define_method(:evaluate, original) if original
  end

  test "quota horaire : un import refusé n'est jamais compté dans la fenêtre" do
    travel_to Time.zone.local(2026, 12, 16, 12, 0, 0) do
      5.times { |i| draft_at(Time.current - 55.minutes - i.minutes) }
      sign_in_as
      assert_no_difference "MenuImport.count" do
        post admin_menu_imports_path, params: { file: jpeg_upload }
      end
      assert_response :too_many_requests

      # 10 min plus tard, le plus ancien est sorti de la fenêtre : un slot est libre.
      travel 10.minutes + 1.second
      assert_difference -> { @restaurant.menu_imports.count } => 1 do
        post admin_menu_imports_path, params: { file: jpeg_upload }
      end
      assert_redirected_to admin_menu_import_path(@restaurant.menu_imports.recent.first)
    end
  end
end
