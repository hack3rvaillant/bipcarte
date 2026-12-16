# frozen_string_literal: true

module RateLimit
  # Enveloppe le store de compteurs (Rails.cache / Solid Cache en production) et
  # normalise toute indisponibilité en `nil` (ou false pour write) :
  # - Solid Cache (Failsafe) renvoie déjà `nil` sur erreur transitoire ;
  # - toute exception d'un autre store est rattrapée ici et sa classe conservée
  #   dans `last_error` pour le log `rate_limit.store_unavailable`.
  # La décision (fail_closed / fail_open) appartient à la politique, pas au store.
  class StoreWrapper
    attr_reader :last_error

    def initialize(store: Rails.cache)
      @store = store
      @last_error = nil
    end

    def increment(key, amount: 1, expires_in:)
      @last_error = nil
      @store.increment(key, amount, expires_in: expires_in)
    rescue StandardError => error
      @last_error = error
      nil
    end

    def read(key)
      @last_error = nil
      @store.read(key)
    rescue StandardError => error
      @last_error = error
      nil
    end

    def write(key, value, expires_in:)
      @last_error = nil
      @store.write(key, value, expires_in: expires_in)
    rescue StandardError => error
      @last_error = error
      false
    end

    def delete(key)
      @last_error = nil
      @store.delete(key)
    rescue StandardError => error
      @last_error = error
      false
    end
  end
end
