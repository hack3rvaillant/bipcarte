require "test_helper"
require "rake"

class OpsPurgeExpiredTrialRestaurantsRakeTaskTest < ActiveSupport::TestCase
  setup do
    Rails.application.load_tasks unless Rake::Task.task_defined?("ops:purge_expired_trial_restaurants")
  end

  def run_task
    Rake::Task["ops:purge_expired_trial_restaurants"].reenable
    capture_io { Rake::Task["ops:purge_expired_trial_restaurants"].invoke }
  end

  test "ops:purge_expired_trial_restaurants purge les essais expirés et affiche les compteurs" do
    expired = Restaurant.create!(name: "Expiré", slug: "rake-expire", trial_ends_at: 2.days.ago)
    active = Restaurant.create!(name: "Actif", slug: "rake-actif", trial_ends_at: 2.days.from_now)
    seed = restaurants(:bipcarte)

    output, = run_task

    assert_not Restaurant.exists?(expired.id)
    assert Restaurant.exists?(active.id)
    assert Restaurant.exists?(seed.id)
    assert_includes output, "[ops:purge_expired_trial_restaurants] purged=1 failed=0"
  end

  test "ops:purge_expired_trial_restaurants est idempotente" do
    Restaurant.create!(name: "Expiré", slug: "rake-expire-2", trial_ends_at: 2.days.ago)
    run_task

    output, = run_task

    assert_includes output, "[ops:purge_expired_trial_restaurants] purged=0 failed=0"
  end
end
