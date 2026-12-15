require "application_system_test_case"

# Non-régression du contraste AA sur /admin/menu : `landing.css` est chargée sur
# toutes les pages par `stylesheet_link_tag :app` ; ses règles d'éléments non
# layerées écrasaient `text-white` des CTA `Ui::ButtonComponent` en `<a>`
# (texte marron sur fond orange = 1,41:1). Mesure du style calculé dans Chrome.
class AdminMenuContrastTest < ApplicationSystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 360, 800 ]

  setup do
    @restaurant = users(:admin).restaurant
    @category = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @item = @restaurant.menu_items.create!(category: @category, name: "Kebab classique", price_cents: 850, position: 0)
  end

  test "les CTA primaires en ancre de /admin/menu gardent un texte blanc et un contraste AA" do
    ui_sign_in_as_admin
    visit "/admin/menu"

    assert_selector "h1", text: "Carte"
    selectors = [ "header.mb-5 a[href='#{new_admin_category_path}']",
                  "section#category_#{@category.id} a[href='#{new_admin_menu_item_path(category_id: @category.id)}']" ]
    selectors.each do |selector|
      couleur = computed_style(selector, "color")
      fond = computed_style(selector, "backgroundColor")

      assert_equal "rgb(255, 255, 255)", couleur, "texte blanc attendu sur le CTA primaire #{selector}"
      assert_equal "rgb(194, 65, 12)", fond, "fond braise attendu sur le CTA primaire #{selector}"
      assert_operator contrast_ratio(couleur, fond), :>=, 4.5, "contraste AA attendu sur #{selector}"
    end
  end

  test "la landing publique conserve la couleur de lien accent-dark" do
    visit "/"

    assert_equal "rgb(154, 52, 18)", computed_style(".section-link a", "color")
    assert_equal "rgb(255, 255, 255)", computed_style(".site-header .btn-primary", "color")
  end

  private

  def computed_style(selector, property)
    page.evaluate_script(<<~JS)
      (() => {
        const el = document.querySelector(#{selector.to_json})
        if (!el) throw new Error("sélecteur introuvable : " + #{selector.to_json})
        return getComputedStyle(el).#{property}
      })()
    JS
  end

  def contrast_ratio(color_a, color_b)
    lum_a = relative_luminance(color_a)
    lum_b = relative_luminance(color_b)
    (lum_a + 0.05) / (lum_b + 0.05)
  end

  def relative_luminance(rgb)
    channels = rgb.scan(/\d+/).map { |canal| canal.to_f / 255 }
    linear = channels.map do |c|
      c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055)**2.4
    end
    (0.2126 * linear[0]) + (0.7152 * linear[1]) + (0.0722 * linear[2])
  end
end
