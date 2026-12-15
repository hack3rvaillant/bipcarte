require "test_helper"

# Garde-fou contre la réintroduction d'un sélecteur `a` global dans une feuille
# de style : une règle nue `a { ... }` fuit dans toute l'application (admin
# compris) et casse le contraste des boutons-liens (cf. landing.css).
class StylesheetScopeTest < ActiveSupport::TestCase
  STYLESHEETS = Rails.root.glob("app/assets/stylesheets/**/*.css")
    .reject { |path| path.to_s.include?("/builds/") }.freeze

  test "aucune feuille de style ne cible globalement tous les liens" do
    offenders = STYLESHEETS.flat_map do |path|
      path.readlines.each_with_index.filter_map do |line, index|
        "#{path.relative_path_from(Rails.root)}:#{index + 1}" if line.match?(/\A\s*a\s*(,|\{)/)
      end
    end

    assert_empty offenders,
                 "Sélecteur `a` global interdit : scopez-le (ex. body.landing-body a) — #{offenders.join(', ')}"
  end
end
