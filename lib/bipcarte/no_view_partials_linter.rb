# frozen_string_literal: true

require "set"

module Bipcarte
  # Linter des vues : interdit le rendu de partials (`render "chemin/partial"`,
  # `render partial: "..."`, `render @collection`, etc.) et impose les
  # ViewComponents (`render Ui::NomComponent.new(...)`).
  #
  # RuboCop n'analyse pas nativement les fichiers `.erb` : ce contrôleur est
  # exécuté par `bin/lint-views` (CI + hook overcommit). La règle et ses
  # exclusions legacy sont portées par la section `Bipcarte/NoViewPartials`
  # de `.rubocop.yml` (cop déclaré dans lib/rubocop/cop/bipcarte/no_view_partials.rb).
  class NoViewPartialsLinter
    MESSAGE = "Partial interdit : utilisez un ViewComponent " \
              "(app/components/ui/<nom>_component.rb) et appelez " \
              "render Ui::<Nom>Component.new(...). " \
              "Voir docs/architecture/vues-viewcomponents.md (COM-68). " \
              "Si le composant n'existe pas encore, créez-le avec son test unitaire (render_inline)."

    Offense = Struct.new(:path, :line, :column, :source, :message, keyword_init: true) do
      def to_s
        "#{path}:#{line}:#{column}: Bipcarte/NoViewPartials: #{message}"
      end
    end

    DEFAULT_GLOBS = %w[
      app/views/**/*.erb
      app/components/**/*.erb
      app/helpers/**/*.rb
    ].freeze

    ERB_TAG = /<%(?![#%])(.*?)-?%>/m
    RENDER_CALL = /\brender\b/
    HTML_COMMENT = /<!--.*?-->/m
    PARTIAL_KEYWORDS = %w[partial collection layout object locals as].freeze

    def initialize(root: Dir.pwd, excluded: [])
      @root = File.expand_path(root)
      @excluded = excluded.map { |path| File.expand_path(path, @root) }.to_set
    end

    # `paths` vide/nil → balayage des globs par défaut (vues, composants, helpers).
    def lint_paths(paths = nil)
      files = paths.nil? || paths.empty? ? default_files : paths.flat_map { |path| expand(path) }
      files.uniq.reject { |path| excluded?(path) }.sort.flat_map { |path| offenses_in(path) }
    end

    def offenses_in(path)
      return [] unless File.file?(path)

      content = File.read(path)
      if path.end_with?(".erb")
        erb_offenses(path, content)
      elsif path.end_with?(".rb")
        ruby_offenses(path, content)
      else
        []
      end
    end

    def partial_render?(args)
      text = args.to_s.lstrip
      text = text.sub(/\A\(/, "").lstrip
      return false if text.empty?
      return true if text.match?(/\A(?:#{PARTIAL_KEYWORDS.join('|')})\s*:/)
      return true if text.start_with?("\"", "'", "%q", "%Q", "@")

      false
    end

    private

    def default_files
      DEFAULT_GLOBS.flat_map { |glob| Dir.glob(File.join(@root, glob)) }
    end

    def expand(path)
      absolute = File.expand_path(path)
      if File.directory?(absolute)
        Dir.glob(File.join(absolute, "**/*.{erb,rb}"))
      else
        [ absolute ]
      end
    end

    def excluded?(path)
      @excluded.include?(File.expand_path(path))
    end

    # Les commentaires HTML sont masqués (en conservant les numéros de ligne)
    # pour que `<!-- <%= render "exemple" %> -->` dans une doc ne soit pas signalé.
    def erb_offenses(path, content)
      masked = content.gsub(HTML_COMMENT) { |comment| comment.gsub(/[^\n]/, " ") }
      masked.to_enum(:scan, ERB_TAG).filter_map do
        match = Regexp.last_match
        tag = match[1]
        next unless tag.match?(RENDER_CALL)

        tag_start = match.begin(0) + match[0].index("<%") + 2
        tag.to_enum(:scan, RENDER_CALL).filter_map do
          render_match = Regexp.last_match
          next unless partial_render?(tag[(render_match.end(0))..])

          index = tag_start + render_match.begin(0)
          offense(path, masked, index)
        end
      end.flatten
    end

    def ruby_offenses(path, content)
      content.each_line.with_index(1).filter_map do |line, number|
        next if line.lstrip.start_with?("#")

        render_match = line.match(/\brender(?:\s*\(|\s)/)
        next unless render_match
        next unless partial_render?(line[render_match.end(0)..])

        Offense.new(
          path: path,
          line: number,
          column: render_match.begin(0) + 1,
          source: line.strip,
          message: MESSAGE
        )
      end
    end

    def offense(path, content, index)
      line = content[0...index].count("\n") + 1
      line_start = content.rindex("\n", index - 1)
      column = index - (line_start || -1)
      source = content.lines[line - 1].to_s.strip
      Offense.new(path: path, line: line, column: column, source: source, message: MESSAGE)
    end
  end
end
