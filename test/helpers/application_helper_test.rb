require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  test "item_label_class applique la variante succès aux labels concernés" do
    assert_equal "bip-tag--vegan", item_label_class("Vegan")
    assert_equal "bip-tag--vegan", item_label_class("Végétarien")
    assert_equal "bip-tag--vegan", item_label_class("Sans gluten")
    assert_equal "", item_label_class("Halal")
    assert_equal "", item_label_class("Inconnu")
  end
end
