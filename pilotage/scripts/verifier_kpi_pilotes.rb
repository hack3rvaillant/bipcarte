# Contrôle de cohérence de pilotage/kpi-pilotes.csv (COM-136).
#
# Usage : ruby pilotage/scripts/verifier_kpi_pilotes.rb
# Code de sortie 0 si le tracker est valide, 1 sinon (liste des écarts sur stdout).

require "csv"
require "date"

CHEMIN = File.expand_path("../kpi-pilotes.csv", __dir__)
COLONNES = %w[
  restaurant_id restaurant ville statut date_installation date_fin_pilote date_passage_payant
  date_maj semaine_reference commandes_semaine commandes_jour_moyen commandes_qr commandes_staff
  part_qr_pct part_staff_pct panier_moyen_eur temps_preparation_median_min
  incidents_total_semaine incidents_bloquants_ouverts adoption_salle_pct nps semaines_sous_20
  seuil_alerte alerte_camille_envoyee_le critere_conversion tarif mrr_eur_ht_mois source
].freeze
STATUTS = %w[a_installer pilote payant arrete].freeze
TARIFS = %w[early_adopter_29 standard_39].freeze
OUI_NON = %w[oui non].freeze
IDENTIFIANTS = %w[P-01 P-02 P-03 P-04 P-05].freeze
COLONNES_DATES = %w[
  date_installation date_fin_pilote date_passage_payant date_maj semaine_reference
  alerte_camille_envoyee_le
].freeze
COLONNES_NUMERIQUES = %w[
  commandes_semaine commandes_jour_moyen commandes_qr commandes_staff part_qr_pct part_staff_pct
  panier_moyen_eur temps_preparation_median_min incidents_total_semaine
  incidents_bloquants_ouverts adoption_salle_pct nps semaines_sous_20 mrr_eur_ht_mois
].freeze

ecarts = []
table = CSV.read(CHEMIN, headers: true)

if table.headers != COLONNES
  ecarts << "En-têtes différents de la référence (#{COLONNES.size} colonnes attendues, #{table.headers.size} lues)"
end

if table.size != IDENTIFIANTS.size
  ecarts << "Nombre de lignes = #{table.size}, attendu #{IDENTIFIANTS.size}"
end

ids = table.map { |ligne| ligne["restaurant_id"] }
if ids.uniq.size != ids.size
  ecarts << "restaurant_id en double : #{ids.tally.select { |_, n| n > 1 }.keys.join(', ')}"
end
(IDENTIFIANTS - ids).each { |id| ecarts << "restaurant_id manquant : #{id}" }
(ids - IDENTIFIANTS).each { |id| ecarts << "restaurant_id inconnu : #{id}" }

table.each_with_index do |ligne, index|
  numero = index + 2
  if ligne.headers.size != COLONNES.size || ligne.fields.size != COLONNES.size
    ecarts << "ligne #{numero} : #{ligne.fields.size} colonnes au lieu de #{COLONNES.size}"
  end

  statut = ligne["statut"].to_s
  ecarts << "ligne #{numero} : statut invalide #{statut.inspect}" unless STATUTS.include?(statut)

  { "seuil_alerte" => OUI_NON, "critere_conversion" => OUI_NON, "tarif" => TARIFS }.each do |colonne, valeurs|
    valeur = ligne[colonne].to_s
    next if valeur.empty? || valeurs.include?(valeur)

    ecarts << "ligne #{numero} : #{colonne} invalide #{valeur.inspect}"
  end

  COLONNES_DATES.each do |colonne|
    valeur = ligne[colonne].to_s
    next if valeur.empty?

    begin
      Date.iso8601(valeur)
    rescue ArgumentError
      ecarts << "ligne #{numero} : #{colonne} n'est pas une date AAAA-MM-JJ (#{valeur.inspect})"
    end
  end

  COLONNES_NUMERIQUES.each do |colonne|
    valeur = ligne[colonne].to_s
    next if valeur.empty?
    next if valeur.match?(/\A\d+(\.\d+)?\z/)

    ecarts << "ligne #{numero} : #{colonne} n'est pas numérique (#{valeur.inspect})"
  end
end

if ecarts.empty?
  puts "kpi-pilotes.csv valide : #{table.size} lignes, #{COLONNES.size} colonnes."
else
  puts "kpi-pilotes.csv INVALIDE :"
  ecarts.each { |ecart| puts "- #{ecart}" }
  exit 1
end
