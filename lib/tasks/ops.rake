namespace :ops do
  desc "Purge RGPD : supprime les commandes de plus de 30 jours (idempotent, verrouillé, même logique que le job quotidien)"
  task purge_expired_orders: :environment do
    counts = PurgeExpiredOrdersJob.new.perform
    puts "[ops:purge_expired_orders] orders=#{counts[:orders]} order_events=#{counts[:order_events]} " \
         "order_items=#{counts[:order_items]} order_rounds=#{counts[:order_rounds]}"
  end
end
