# frozen_string_literal: true

require "rubocop"

module RuboCop
  module Cop
    module Bipcarte
      # Interdit `html_safe` et `raw(...)` sur des données dynamiques : XSS.
      # Pour du HTML de confiance (fragments générés par Rails), utiliser des helpers ERB (`tag`, `content_tag`)
      # ou `sanitize` avec une liste blanche explicite.
      class NoUnsafeHtml < Base
        MSG = "Évite `html_safe`/`raw` : risque XSS. Utilise `sanitize` (liste blanche) ou des helpers ERB sûrs (tag/content_tag)."

        RESTRICT_ON_SEND = %i[html_safe raw].freeze

        def on_send(node)
          return unless RESTRICT_ON_SEND.include?(node.method_name)

          add_offense(node)
        end
      end
    end
  end
end
