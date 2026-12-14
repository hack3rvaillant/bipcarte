require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  test "station_label traduit les postes connus et capitalise les autres" do
    assert_equal "Cuisine", station_label("cuisine")
    assert_equal "Bar", station_label("bar")
    assert_equal "Dessert", station_label("dessert")
  end

  test "kitchen_section_title donne les titres des colonnes du KDS" do
    assert_equal "Nouvelles", kitchen_section_title("received")
    assert_equal "En préparation", kitchen_section_title("preparing")
    assert_equal "Prêtes", kitchen_section_title("ready")
    assert_equal "served", kitchen_section_title("served")
  end

  test "option_delta_label formate les suppléments et masque les options incluses" do
    assert_nil option_delta_label(0)
    assert_equal "+2,50 €", option_delta_label(250)
  end
end
