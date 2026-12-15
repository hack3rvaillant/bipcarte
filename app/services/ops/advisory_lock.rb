module Ops
  # Verrou consultatif PostgreSQL pour les jobs d'alerting récurrents (COM-42) :
  # une seule exécution concurrente par clé, verrou toujours relâché (ensure).
  module AdvisoryLock
    private
      # Retourne le résultat du bloc, ou nil si le verrou est déjà détenu par une
      # autre exécution.
      def with_advisory_lock(key)
        ActiveRecord::Base.connection_pool.with_connection do |connection|
          if try_lock(connection, key)
            begin
              yield
            ensure
              unlock(connection, key)
            end
          else
            Rails.logger.info("[#{self.class.name}] verrou #{key} déjà détenu : exécution ignorée")
            nil
          end
        end
      end

      # `uncached` : le résultat de pg_try_advisory_lock ne doit jamais sortir du
      # query cache (un `false` mémoïsé ferait ignorer toutes les exécutions suivantes).
      def try_lock(connection, key)
        connection.uncached do
          locked = connection.select_value(
            ActiveRecord::Base.sanitize_sql_array([ "SELECT pg_try_advisory_lock(?)", key ])
          )
          ActiveModel::Type::Boolean.new.cast(locked)
        end
      end

      def unlock(connection, key)
        connection.uncached do
          connection.select_value(
            ActiveRecord::Base.sanitize_sql_array([ "SELECT pg_advisory_unlock(?)", key ])
          )
        end
      rescue StandardError => error
        Rails.logger.warn("[#{self.class.name}] échec de libération du verrou (#{error.class.name})")
      end
  end
end
