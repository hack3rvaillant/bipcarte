require "test_helper"
require "nokogiri"

class PublicErrorPagesTest < ActiveSupport::TestCase
  PAGES = {
    "404.html" => "Cette page n'existe pas.",
    "422.html" => "Cette action n'a pas pu être effectuée.",
    "500.html" => "Un souci est survenu de notre côté."
  }.freeze

  test "les pages d'erreur publiques sont en français, avec l'identité Bipcarte et un retour à l'accueil" do
    PAGES.each do |file, heading|
      html = File.read(Rails.public_path.join(file))
      doc = Nokogiri::HTML(html)

      assert_equal "fr", doc.at_css("html")["lang"], "#{file} doit déclarer lang=fr"
      assert_includes doc.title, "Bipcarte"
      assert_includes doc.at_css("title").text, "Bipcarte"
      assert_equal heading, doc.at_css("h1").text.strip
      assert_equal "Bipcarte", doc.at_css(".brand").text.strip
      assert doc.at_css(".brand svg rect"), "#{file} doit afficher la marque Bipcarte"
      assert_equal "/", doc.at_css("a.button")["href"]
      assert_includes doc.at_css("a.button").text, "Retour à l'accueil"
      assert doc.at_css("meta[name='robots'][content='noindex, nofollow']")
      refute_match(/<script/i, html, "#{file} ne doit charger aucun script")
      refute_match(/<link[^>]+stylesheet/i, html, "#{file} ne doit charger aucune feuille externe")
      refute_match(/\bsrc=/i, html, "#{file} ne doit charger aucune ressource distante")
      refute_match(/url\(\s*['"]?https?:/i, html, "#{file} ne doit appeler aucune URL externe")
    end
  end
end
