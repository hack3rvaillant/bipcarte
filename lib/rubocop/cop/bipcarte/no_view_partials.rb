# frozen_string_literal: true

require "rubocop"
require_relative "../../../bipcarte/no_view_partials_linter"

module RuboCop
  module Cop
    module Bipcarte
      # Interdit le rendu de partials dans les vues : toute UI passe par un
      # ViewComponent (`render Ui::NomComponent.new(...)`).
      #
      # Ce cop est le volet Ruby de la règle : `bin/rubocop` analyse les
      # fichiers `.rb` (helpers, contrôleurs, composants Ruby) et signale
      # `render "x/y"`, `render partial:`, `render @collection`, etc. avec le
      # message complet. En contrôleur, `render "home/index"` (template
      # complet) et `render :new` restent autorisés ; seuls `partial:`,
      # `collection:` et `render @collection` sont refusés.
      #
      # Les vues `.erb` (et les composants `.html.erb`), que RuboCop ne parse
      # pas, sont contrôlées par `bin/lint-views`
      # (Bipcarte::NoViewPartialsLinter), appelé par `bin/ci`, la CI et overcommit.
      # Les exclusions legacy (`Exclude` dans `.rubocop.yml`) ne concernent que
      # des `.erb` : elles ne sont lues que par `bin/lint-views`.
      class NoViewPartials < Base
        MSG = ::Bipcarte::NoViewPartialsLinter::MESSAGE
        RESTRICT_ON_SEND = %i[render].freeze

        def on_send(node)
          return unless node.method_name == :render
          return unless partial_render?(node)

          add_offense(node.loc.selector)
        end

        private

        def partial_render?(node)
          first = node.arguments.first
          return false unless first
          return true if first.ivar_type?
          return hash_partial?(first, controller?) if first.hash_type?

          # En contrôleur, `render "template"` rend un template complet ;
          # en helper/composant Ruby, une chaîne est un partial.
          return false if controller?

          first.str_type? || first.dstr_type?
        end

        def controller?
          path = processed_source&.path.to_s
          path.include?("/app/controllers/") || path.start_with?("app/controllers/")
        end

        def hash_partial?(node, controller)
          keywords = controller ? ::Bipcarte::NoViewPartialsLinter::CONTROLLER_PARTIAL_KEYWORDS :
                                  ::Bipcarte::NoViewPartialsLinter::PARTIAL_KEYWORDS
          node.pairs.any? { |pair| pair.key.sym_type? && keywords.include?(pair.key.value.to_s) }
        end
      end
    end
  end
end
