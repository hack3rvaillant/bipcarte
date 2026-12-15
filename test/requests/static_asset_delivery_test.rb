require "test_helper"

# Lock d'asset : Propshaft doit résoudre le son d'alerte « commande prête » en prod.
class StaticAssetDeliveryTest < ActiveSupport::TestCase
  test "le son d'alerte bell.wav est résolu par Propshaft" do
    asset = Rails.application.assets.load_path.find("bell.wav")

    assert asset, "bell.wav doit être trouvé dans un chemin d'assets Propshaft (app/assets/audios)"
    assert_equal Rails.root.join("app/assets/audios/bell.wav"), asset.path
    assert_operator asset.path.size, :>, 0
  end
end
