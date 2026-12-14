# frozen_string_literal: true

require "rubocop"

module RuboCop
  module Cop
    module Bipcarte
      # Interdit l'interpolation de chaîne dans les requêtes SQL brutes
      # (`where("slug = '#{x}'")`, `order("... #{x}")`, ...) : injection SQL.
      # Passer des bindings : `where(slug: x)`, `where("slug = ?", x)`, `order(Arel.sql(...))` avec valeur contrôlée.
      class NoSqlStringInterpolation < Base
        MSG = "N'interpole pas de valeurs dans une requête SQL : utilise des bindings (`where(slug: x)` ou `where(\"slug = ?\", x)`) — risque d'injection SQL."
        RESTRICT_ON_SEND = %i[where not where! order reorder joins left_joins group having select from pluck pick in_batches].freeze

        def on_send(node)
          return unless RESTRICT_ON_SEND.include?(node.method_name)

          node.arguments.each do |arg|
            next unless arg.each_node(:dstr).any?

            add_offense(arg)
          end
        end
      end
    end
  end
end
