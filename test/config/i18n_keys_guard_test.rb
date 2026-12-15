require "test_helper"

# Garde-fous du verrou i18n (COM-103) : une clé de locale devenue orpheline ou
# un appel à une clé inexistante fait échouer la suite.
class I18nKeysGuardTest < ActiveSupport::TestCase
  LOCALE_FILE = Rails.root.join("config/locales/fr-FR.yml")
  BIPCARTE_ROOT = "bipcarte"
  PLURAL_KEYS = %w[zero one two few many other].freeze

  # Liste blanche MINIMALE : seules les clés référencées par interpolation
  # (invisibles à une recherche littérale) sont listées ici, avec leur raison.
  # Elles passent par ApplicationHelper :
  #   - station_label         : I18n.t("bipcarte.helpers.station.#{key}") (MenuItem::STATIONS)
  #   - kitchen_section_title : I18n.t("bipcarte.helpers.kitchen_section.#{key}")
  # Ne jamais ajouter une clé ici pour masquer un texte inutilisé : supprimer
  # la clé de fr-FR.yml ou la référencer explicitement.
  DYNAMIC_REFERENCES = {
    "bipcarte.helpers.station.cuisine" => "ApplicationHelper#station_label (poste MenuItem::STATIONS)",
    "bipcarte.helpers.station.bar" => "ApplicationHelper#station_label (poste MenuItem::STATIONS)",
    "bipcarte.helpers.kitchen_section.received" => "ApplicationHelper#kitchen_section_title (colonne KDS)",
    "bipcarte.helpers.kitchen_section.preparing" => "ApplicationHelper#kitchen_section_title (colonne KDS)",
    "bipcarte.helpers.kitchen_section.ready" => "ApplicationHelper#kitchen_section_title (colonne KDS)"
  }.freeze

  # Formes couvertes : t("bipcarte.x"), I18n.t("bipcarte.x"), t('bipcarte.x'),
  # t "bipcarte.x", t(:bipcarte.x), I18n.t :bipcarte.x.
  STATIC_BIPCARTE_CALL = /
    (?<![A-Za-z0-9_.])(?:I18n\.)?t
    (?:\(\s*|\s+)
    (?::(bipcarte\.[A-Za-z0-9_.]+)|["'](bipcarte\.[A-Za-z0-9_.]+)["'])
  /x

  test "chaque clé bipcarte.* de fr-FR.yml est référencée dans app/ ou test/" do
    keys = bipcarte_keys
    orphans = orphans_for(keys, reference_corpus, app_sources)

    assert_empty orphans,
                 "Clés bipcarte.* orphelines (référencer dans app/test, supprimer de fr-FR.yml, " \
                 "ou justifier dans DYNAMIC_REFERENCES) : #{orphans.join(", ")}"

    stale = DYNAMIC_REFERENCES.keys.reject { |key| keys.include?(key) }
    assert_empty stale, "DYNAMIC_REFERENCES cite des clés absentes de fr-FR.yml : #{stale.join(", ")}"

    unused_dynamic = DYNAMIC_REFERENCES.keys.reject { |key| dynamic_prefix_used_in_app?(key, app_corpus) }
    assert_empty unused_dynamic,
                 "DYNAMIC_REFERENCES cite des clés dont le préfixe interpolé n'existe plus dans app/ " \
                 "(retirer l'entrée ou référencer la clé explicitement) : #{unused_dynamic.join(", ")}"
  end

  test "toute clé statique bipcarte.* passée à t() dans app/ existe dans fr-FR.yml" do
    keys = bipcarte_keys
    missing = missing_static_keys(keys, static_bipcarte_calls)

    assert_empty missing,
                 "Clés statiques passées à t(...) dans app/ absentes de config/locales/fr-FR.yml : #{missing.join(", ")}"
  end

  # --- Tests de non-régression du garde-fou lui-même (fixtures synthétiques) ---

  test "flatten_keys traite un hash de pluralisation comme une seule clé" do
    data = {
      "helpers" => { "pluriel_test" => { "one" => "un", "other" => "des" } },
      "simple" => "texte"
    }

    assert_equal [ "bipcarte.helpers.pluriel_test", "bipcarte.simple" ],
                 flatten_keys(data, BIPCARTE_ROOT)
  end

  test "orphans_for détecte une clé orpheline et accepte une clé référencée" do
    keys = [ "bipcarte.helpers.station.cuisine", "bipcarte.flash.admin.orpheline" ]
    corpus = 'I18n.t("bipcarte.helpers.station.cuisine")'

    assert_equal [ "bipcarte.flash.admin.orpheline" ],
                 orphans_for(keys, corpus, corpus)
  end

  test "orphans_for exige une frontière de segment (pas de préfixe accepté comme référence)" do
    keys = [ "bipcarte.helpers.station.cuis" ]
    corpus = 't("bipcarte.helpers.station.cuisine")'

    assert_equal [ "bipcarte.helpers.station.cuis" ],
                 orphans_for(keys, corpus, corpus)
  end

  test "orphans_for reconnaît une clé dynamique dont le préfixe interpolé et la feuille littérale sont dans le même fichier" do
    keys = [ "bipcarte.menu_import_vision.timeout", "bipcarte.menu_import_vision.orpheline" ]
    app_source = <<~RUBY
      I18n.t("bipcarte.menu_import_vision.\#{key}")
      raise TimeoutError, message(:timeout)
    RUBY

    assert_equal [ "bipcarte.menu_import_vision.orpheline" ],
                 orphans_for(keys, "", [ app_source ])
  end

  test "static_bipcarte_calls reconnaît les formes chaîne, symbole et sans parenthèses" do
    source = <<~RUBY
      t("bipcarte.a.un")
      I18n.t('bipcarte.a.deux')
      t "bipcarte.a.trois"
      t(:bipcarte.a.quatre)
      I18n.t :bipcarte.a.cinq
    RUBY

    assert_equal %w[bipcarte.a.un bipcarte.a.deux bipcarte.a.trois bipcarte.a.quatre bipcarte.a.cinq],
                 static_bipcarte_calls_in(source)
  end

  private
    def bipcarte_keys
      keys_for_locale(YAML.load_file(LOCALE_FILE).fetch("fr-FR"))
    end

    def keys_for_locale(locale_data)
      flatten_keys(locale_data.fetch(BIPCARTE_ROOT), BIPCARTE_ROOT)
    end

    def flatten_keys(value, prefix)
      return [ prefix ] unless value.is_a?(Hash)
      # Hash de pluralisation rails-i18n (one/other/...) : la clé référencée est
      # le parent, pas ses variantes linguistiques.
      return [ prefix ] if plural_hash?(value)

      value.flat_map { |key, child| flatten_keys(child, "#{prefix}.#{key}") }
    end

    def plural_hash?(hash)
      hash.any? && (hash.keys.map(&:to_s) - PLURAL_KEYS).empty?
    end

    def orphans_for(keys, corpus, app_sources)
      sources = Array(app_sources)
      keys.reject do |key|
        referenced_in?(corpus, key) ||
          dynamic_reference_in_app?(key, sources) ||
          (DYNAMIC_REFERENCES.key?(key) && dynamic_prefix_used_in_app?(key, sources.join("\n")))
      end
    end

    def referenced_in?(corpus, key)
      corpus.match?(/#{Regexp.escape(key)}(?![A-Za-z0-9_.])/)
    end

    # Clé construite par interpolation dans app/ (ex.
    # I18n.t("bipcarte.menu_import_vision.#{key}")) : on exige que le préfixe
    # interpolé ET la feuille littérale (:timeout, "timeout") soient présents
    # dans le même fichier source, pour qu'une clé orpheline ne soit pas
    # masquée par simple voisinage.
    def dynamic_reference_in_app?(key, app_sources)
      parent = key.split(".")[0..-2].join(".")
      leaf = key.split(".").last
      leaf_literal = /(?::|["'])#{Regexp.escape(leaf)}(?![A-Za-z0-9_])/
      app_sources.any? do |source|
        source.include?("#{parent}.#" + "{") && source.match?(leaf_literal)
      end
    end

    # Le préfixe interpolé attendu pour une entrée de DYNAMIC_REFERENCES est son
    # chemin parent suivi de `.#{` (ex. bipcarte.helpers.station.#{key}).
    def dynamic_prefix_used_in_app?(key, app_source)
      parent = key.split(".")[0..-2].join(".")
      app_source.include?("#{parent}.#" + "{")
    end

    # Corpus de références : tout app/ et test/, sauf ce test lui-même (ses
    # constantes citent des clés et rendraient le garde-fou auto-satisfait).
    def reference_corpus
      @reference_corpus ||= [ app_corpus, test_corpus ].join("\n")
    end

    def app_corpus
      @app_corpus ||= app_sources.join("\n")
    end

    def app_sources
      @app_sources ||= files_under("app/**/*").map { |file| File.read(file) }
    end

    def test_corpus
      @test_corpus ||= corpus_for("test/**/*")
    end

    def corpus_for(glob)
      files_under(glob).map { |file| File.read(file) }.join("\n")
    end

    def static_bipcarte_calls
      files_under("app/**/*.{rb,erb,rake,js}").flat_map { |file| static_bipcarte_calls_in(File.read(file)) }
    end

    def static_bipcarte_calls_in(source)
      source.scan(STATIC_BIPCARTE_CALL).map { |symbol_key, string_key| symbol_key || string_key }
    end

    def missing_static_keys(keys, calls)
      calls.reject { |key| keys.include?(key) }.uniq.sort
    end

    def files_under(glob)
      Dir.glob(Rails.root.join(glob).to_s).select do |file|
        File.file?(file) &&
          file.match?(/\.(rb|erb|rake|js|yml)\z/) &&
          File.expand_path(file) != File.expand_path(__FILE__)
      end
    end
end
