# Les modèles SolidQueue (SolidQueue::FailedExecution, SolidQueue::Job, ...) sont
# testés par RecurringJobFailureAlertJob. En production ils vivent dans la base
# `queue` (db/queue_schema.rb) ; en test, SolidQueue::Record se connecte à la
# base principale (config.solid_queue.connects_to n'est posé qu'en production).
# On crée donc les tables Solid Queue dans la base de test, une seule fois, si
# elles n'existent pas encore — sans toucher au schéma applicatif.
module SolidQueueTablesHelper
  def self.ensure_tables!
    return if ActiveRecord::Base.connection.table_exists?("solid_queue_jobs")

    previous_verbose = ActiveRecord::Schema.verbose
    ActiveRecord::Schema.verbose = false
    load Rails.root.join("db/queue_schema.rb").to_s
  ensure
    ActiveRecord::Schema.verbose = previous_verbose
  end
end

SolidQueueTablesHelper.ensure_tables!
