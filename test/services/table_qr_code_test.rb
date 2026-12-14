require "test_helper"
require "nokogiri"

class TableQrCodeTest < ActiveSupport::TestCase
  URL = "https://bipcarte.fr/r/bipcarte/t/token-de-test-123456".freeze

  test "génère un SVG inline bien formé" do
    svg = TableQrCode.new(URL).svg

    assert svg.start_with?("<svg"), "le SVG doit commencer par la balise <svg>"
    assert svg.end_with?("</svg>")
    document = Nokogiri::XML(svg) { |config| config.strict }
    assert_equal "svg", document.root.name
    assert_equal "http://www.w3.org/2000/svg", document.root.namespace.href
    assert_present document.root["viewBox"]
    assert_present svg[/<path d="M[^"]+"/], "le QR doit contenir un tracé de modules"
  end

  test "aucune ressource externe dans le SVG (génération 100 % locale)" do
    svg = TableQrCode.new(URL).svg

    assert_no_match(/<image|xlink:href|href=/, svg)
    assert_no_match(/https?:\/\/(?!www\.w3\.org)/, svg)
  end

  test "le SVG dépend de l'URL encodée et reste déterministe" do
    premier = TableQrCode.new(URL).svg

    assert_equal premier, TableQrCode.new(URL).svg
    assert_not_equal premier, TableQrCode.new("#{URL}-autre").svg
  end

  test "les données encodées contiennent l'URL" do
    # RQRCode expose la matrice de modules ; on vérifie que deux URL proches
    # produisent bien deux matrices différentes (le QR encode l'URL complète).
    qr = RQRCode::QRCode.new(URL, level: TableQrCode::LEVEL)
    assert_equal qr.modules, RQRCode::QRCode.new(URL, level: TableQrCode::LEVEL).modules
    assert_not_equal qr.modules, RQRCode::QRCode.new("https://bipcarte.fr/r/bipcarte/t/xyz", level: TableQrCode::LEVEL).modules
  end

  private
    def assert_present(value, message = "valeur attendue non vide")
      assert value.present?, message
    end
end
