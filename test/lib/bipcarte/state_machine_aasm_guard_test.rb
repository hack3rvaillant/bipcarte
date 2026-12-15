# frozen_string_literal: true

require "test_helper"

# Garde-fou complémentaire du cop Bipcarte/StateMachineAasm (COM-86) :
# toute table avec une colonne `status`, `state` ou suffixée `*_status`/`*_state`
# a un modèle qui inclut AASM.
# Une colonne technique sans cycle de vie doit passer par la liste blanche
# EXEMPTIONS, justifiée par écrit et validée par Théo (CTO).
class StateMachineAasmGuardTest < ActiveSupport::TestCase
  SCHEMA_PATH = Rails.root.join("db/schema.rb")
  MODELS_DIR = Rails.root.join("app/models")
  LIFECYCLE_COLUMN_PATTERN = /\A(?:[a-z0-9_]+_)?(?:status|state)\z/

  # Liste blanche minimale des modèles ayant une colonne `status`/`state`/`*_status`/`*_state`
  # technique SANS cycle de vie (ex. journal d'audit, drapeau figé, pas de transitions).
  # Chaque entrée exige une justification écrite et la validation de Théo.
  # Format : "nom_du_fichier_sans_ext" => "justification".
  EXEMPTIONS = {
    "order_event" => "Journal d'audit des transitions de Order (from_status/to_status figés à la " \
                     "création, aucune transition ni mise à jour) : validé par Théo (CTO)."
  }.freeze

  def schema_tables_with_status_or_state
    schema = File.read(SCHEMA_PATH)
    tables = []

    schema.scan(/create_table "([^"]+)".*?\n  end/m) do |(table)|
      block = Regexp.last_match(0)
      tables << table if lifecycle_column?(block)
    end

    tables
  end

  def lifecycle_column?(table_block)
    table_block.scan(/^\s*t\.\w+\s+"([^"]+)"/).flatten.any? do |column|
      LIFECYCLE_COLUMN_PATTERN.match?(column)
    end
  end

  def table_name_for(model_path)
    source = File.read(model_path)
    explicit = source[/^\s*self\.table_name\s*=\s*["']([^"']+)["']/, 1]
    explicit || File.basename(model_path, ".rb").pluralize
  end

  def aasm_included?(model_path)
    File.read(model_path).match?(/^\s*include\s+(::)?AASM\b/)
  end

  test "chaque modèle dont la table a une colonne status, state ou *_status/*_state contient include AASM" do
    tables = schema_tables_with_status_or_state
    assert tables.any?, "db/schema.rb doit contenir au moins une table avec status ou state"

    offenders = []
    models_with_lifecycle_column = 0

    Dir[MODELS_DIR.join("*.rb")].sort.each do |model_path|
      table = table_name_for(model_path)
      next unless tables.include?(table)

      model_name = File.basename(model_path, ".rb")
      models_with_lifecycle_column += 1
      next if aasm_included?(model_path)
      next if EXEMPTIONS.key?(model_name)

      offenders << model_name
    end

    assert models_with_lifecycle_column.positive?,
           "aucun modèle ne correspond aux tables avec status/state : le test de garde ne vérifie rien"
    assert_empty offenders,
                 "Modèles avec colonne status/state sans `include AASM` : #{offenders.join(', ')} " \
                 "(migrer sous AASM ou justifier une exemption validée par Théo dans EXEMPTIONS)"
  end

  test "chaque entrée de la liste blanche pointe vers un modèle existant et justifié" do
    assert_kind_of Hash, EXEMPTIONS

    EXEMPTIONS.each do |model_name, justification|
      model_path = MODELS_DIR.join("#{model_name}.rb")

      assert File.exist?(model_path), "Entrée de liste blanche obsolète : #{model_name} (modèle disparu)"
      assert justification.to_s.strip.present?, "Entrée de liste blanche sans justification : #{model_name}"
    end
  end

  test "les tables avec colonne status ou state ont un modèle correspondant" do
    tables = schema_tables_with_status_or_state
    model_tables = Dir[MODELS_DIR.join("*.rb")].map { |path| table_name_for(path) }
    missing = tables - model_tables

    assert_empty missing,
                 "Tables avec colonne status/state sans modèle app/models : #{missing.join(', ')} " \
                 "(ajouter le modèle avec `include AASM` ou retirer la colonne)"
  end
end
