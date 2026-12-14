namespace :demo do
  desc "Réinitialise la démo (seed complet + commandes du jour) — dev et staging uniquement"
  task reset: :environment do
    unless DemoOrdersSeeder.reset_allowed?
      abort "demo:reset est réservé au développement et au staging (STAGING_PROTECTED=true). Refusé en production."
    end

    ENV["SEED_DEMO_ORDERS"] = "true"
    load Rails.root.join("db/seeds.rb")
  end
end
