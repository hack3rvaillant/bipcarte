# frozen_string_literal: true

require "rubocop"
require_relative "../../../bipcarte/no_view_partials_linter"

module RuboCop
  module Cop
    module Bipcarte
      # Interdit le rendu de partials dans les vues : toute UI passe par un
      # ViewComponent (`render Ui::NomComponent.new(...)`).
      #
      # RuboCop ne parse pas les fichiers `.erb` : ce cop existe pour porter la
      # configuration (Enabled, Severity: error, Include, Exclude legacy dans
      # `.rubocop.yml`) et le nom de la règle. L'analyse effective des vues
      # (ERB + helpers Ruby) est faite par `bin/lint-views`
      # (Bipcarte::NoViewPartialsLinter), appelé par `bin/ci`, la CI et overcommit.
      class NoViewPartials < Base
        MSG = ::Bipcarte::NoViewPartialsLinter::MESSAGE

        # Les vues sont contrôlées par bin/lint-views ; rien à signaler ici.
        def on_new_investigation
          nil
        end
      end
    end
  end
end
