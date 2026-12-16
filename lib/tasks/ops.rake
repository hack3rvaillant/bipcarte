namespace :ops do
  desc "Purge RGPD : supprime les commandes de plus de 30 jours (idempotent, verrouillé, même logique que le job quotidien)"
  task purge_expired_orders: :environment do
    counts = PurgeExpiredOrdersJob.new.perform
    puts "[ops:purge_expired_orders] orders=#{counts[:orders]} order_events=#{counts[:order_events]} " \
         "order_items=#{counts[:order_items]} order_rounds=#{counts[:order_rounds]}"
  end

  desc "Purge des essais de 14 jours expirés : supprime les restaurants échus et toutes leurs données (idempotent)"
  task purge_expired_trial_restaurants: :environment do
    counts = PurgeExpiredTrialRestaurantsJob.perform_now
    puts "[ops:purge_expired_trial_restaurants] purged=#{counts[:purged]} failed=#{counts[:failed]}"
  end

  desc "Envoie une alerte de test sur le canal ops configuré (sans afficher de secret)"
  task test_alert: :environment do
    sent = AlertNotifier.notify(
      title: "Test alerte Bipcarte",
      body: "Validation manuelle du canal ops (ops:test_alert)",
      severity: :warning,
      source: "ops:test_alert"
    )
    puts "[ops:test_alert] envoyee=#{sent ? 'oui' : 'non'}"
  end
end
