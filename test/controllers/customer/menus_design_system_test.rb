require "test_helper"

# Intégration progressive du design system Tailwind (COM-73) — carte client.
# Vérifie que la vue utilise les composants Ui::* du design system (utilitaires
# Tailwind + hooks de test historiques conservés) et que les règles legacy correspondantes ont été
# supprimées d'application.css (elles sont non-layerées et priment sur Tailwind).
class CustomerMenusDesignSystemTest < ActionDispatch::IntegrationTest
  # Sélecteurs legacy de la carte client migrés vers Tailwind (ne doivent plus
  # être définis dans application.css : règles non-layerées qui priment sur Tailwind).
  LEGACY_CUSTOMER_SELECTORS = %w[
    .customer-menu .menu-header .table-badge .active-orders .menu-categories
    .menu-item .item-summary .item-sheet .cart-toggle .cart-drawer .cart-line
    .option .note-input .sheet-error .add-button
  ].freeze

  # Sélecteurs legacy partagés encore utilisés par les écrans non migrés
  # (/staff F26, admin) : doivent rester définis dans `@layer base` tant que ces
  # écrans ne sont pas convertis (revue Inès — rebase sur main).
  LEGACY_SHARED_SELECTORS = %w[
    button-primary button-secondary option-group option-group-name
    option-group-meta option-group-required option-name option-delta
    item-name item-description menu-restaurant-name
  ].freeze

  MIGRATED_VIEW_PATHS = %w[
    app/views/customer/menus/show.html.erb
    app/views/customer/menus/not_found.html.erb
  ].freeze

  setup do
    @restaurant = Restaurant.create!(name: "Kebab du Coin", slug: "bipcarte")
    @table = @restaurant.tables.create!(label: "Table 7", token: "table-12-abc123", active: true)
    @kebabs = @restaurant.categories.create!(name: "Kebabs", position: 0)
    @kebab = @restaurant.menu_items.create!(category: @kebabs, name: "Kebab classique", price_cents: 850,
      description: "Galette, dinde, crudités, sauce.", kcal: 620, labels: %w[halal],
      allergens: %w[gluten lait moutarde], station: "cuisine", position: 0, available: true)
    @taille = @kebab.option_groups.create!(name: "Taille", required: true, min_sel: 1, max_sel: 1, position: 0)
    @taille.options.create!(name: "Normal", price_delta_cents: 0, position: 0)
    @taille.options.create!(name: "XXL", price_delta_cents: 250, position: 1)
  end

  test "la carte utilise le conteneur, l'en-tête collant et la pastille de table du design system" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select "main.max-w-client"
    assert_select "main.pb-28"
    assert_select "header.sticky.top-0"
    assert_select ".table-badge.rounded-full.bg-ink.text-white", "Table 7"
    assert_select ".menu-restaurant-name.text-xl.font-bold", "Kebab du Coin"
  end

  test "les plats et leurs actions utilisent les composants Ui::* (prix, badge, bouton)" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select "#item-#{@kebab.id} .item-price.bip-nums", text: /8,50 €/
    assert_select "#item-#{@kebab.id} .item-label.rounded-full", "Halal"
    assert_select "#item-#{@kebab.id} button.add-button.bip-focus.min-h-11[data-action='cart#openSheet']",
      "Ajouter"
  end

  test "la feuille d'options est portée par Ui::BottomSheetComponent avec les données du panier" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select "dialog#item-sheet-#{@kebab.id}.bottom-sheet[data-cart-sheet][data-item-id='#{@kebab.id}']" \
                  "[data-item-name='Kebab classique'][data-price-cents='850'][aria-label='Kebab classique']"
    assert_select "dialog#item-sheet-#{@kebab.id} h3", "Kebab classique"
    assert_select "dialog#item-sheet-#{@kebab.id} fieldset.option-group.rounded-lg"
    assert_select "dialog#item-sheet-#{@kebab.id} textarea[name='note'][maxlength='140']" \
                  ".bip-focus[data-cart-note][data-action='input->cart#updateNoteCounter']"
    assert_select "dialog#item-sheet-#{@kebab.id} button.bip-focus.min-h-11", text: "Ajouter au panier"
  end

  test "le panier est porté par Ui::BottomSheetComponent et le bouton flottant utilise les utilitaires" do
    get "/r/bipcarte/t/table-12-abc123"

    assert_response :success
    assert_select "button.cart-toggle.bip-focus.min-h-12", text: /Panier \(0\)/
    assert_select "dialog#cart-drawer.bottom-sheet[data-cart-target='drawer'][aria-label='Votre panier']"
    assert_select "dialog#cart-drawer .cart-total-value.bip-nums", text: "0,00 €"
  end

  test "les règles CSS legacy de la carte client ne sont plus définies dans application.css" do
    css = application_css

    LEGACY_CUSTOMER_SELECTORS.each do |selector|
      assert_no_match(/^\s*#{Regexp.escape(selector)}[\s,{:]/, css,
        "#{selector} ne doit plus être défini dans application.css (migré vers Tailwind)")
    end
  end

  test "le socle de règles partagé est conservé dans application.css (écrans non migrés)" do
    css = application_css

    # Cible tactile ≥ 44 px sur les boutons button_to de l'admin non migré (revue Inès).
    # Règle obligatoirement dans `@layer base` : une règle non-layerée primerait
    # sur les utilitaires Tailwind (min-h-12/min-h-13) des boutons migrés.
    base_layer = css[/@layer\s+base\s*\{(.*?)^\}/m, 1]
    assert base_layer, "application.css doit déclarer un bloc @layer base pour le socle bouton"
    assert_match(/^\s*button\s*\{[^}]*\bmin-height:\s*44px/m, base_layer,
      "button { min-height: 44px } doit rester défini dans @layer base")
    hors_base = css.sub(/@layer\s+base\s*\{.*?^\}/m, "")
    assert_no_match(/^\s*button[\s,{]/, hors_base,
      "aucune règle button { } non-layerée ne doit subsister (elle écraserait min-h-12/min-h-13)")
    # Focus visible global du socle.
    assert_match(/^\s*button:focus-visible,/, css, "le focus visible global doit rester défini")
    # Stylage admin conservé (lot admin à venir).
    assert_match(/^\s*\.admin-option-groups \.option-group\s*\{/, css,
      ".admin-option-groups .option-group doit rester stylé")
    assert_match(/^\s*\.admin-option-groups \.option\s*\{[^}]*\bdisplay:\s*flex/m, css,
      ".admin-option-groups .option doit rester stylé (liste des options admin)")
    assert_match(/^\s*\.admin-option-groups \.option\s*\{[^}]*\bmin-height:\s*44px/m, css,
      ".admin-option-groups .option doit garder une cible tactile ≥ 44 px")
    assert_match(/^\s*\.admin-option-groups \.option-name\s*\{[^}]*flex:\s*1 1 auto/m, css,
      ".admin-option-groups .option-name doit rester stylé")
  end

  test "les sélecteurs legacy encore utilisés par les écrans non migrés restent définis dans @layer base" do
    css = application_css
    base_layer = css[/@layer\s+base\s*\{(.*?)^\}/m, 1]
    assert base_layer, "application.css doit déclarer un bloc @layer base"

    # Garde inverse : tout sélecteur legacy supprimé qui est encore référencé par
    # une vue/composant non migré (/staff, admin, cuisine) doit rester défini.
    used_classes = unmigrated_view_class_tokens
    LEGACY_SHARED_SELECTORS.each do |selector|
      next unless used_classes.include?(selector)

      assert_match(/^\s*\.#{Regexp.escape(selector)}\s*\{/, base_layer,
        ".#{selector} est encore utilisé par un écran non migré et doit rester défini dans @layer base")
    end
  end

  private

  def application_css
    File.read(Rails.root.join("app/assets/stylesheets/application.css"))
  end

  # Classes référencées par les vues/composants hors écrans migrés (carte client,
  # styleguide) via `class="..."`, `class: "..."` ou `classes: "..."`.
  def unmigrated_view_class_tokens
    root = Rails.root.to_s
    files = Dir.glob(Rails.root.join("app/views/**/*.erb")) +
      Dir.glob(Rails.root.join("app/components/**/*.{rb,erb}"))
    files.reject do |path|
      relative = path.delete_prefix("#{root}/")
      MIGRATED_VIEW_PATHS.include?(relative) || relative.start_with?("app/views/styleguide/")
    end.flat_map do |path|
      File.read(path).scan(/\bclass(?:Name|es)?\s*[:=]\s*["']([^"']*)["']/).flatten.flat_map(&:split)
    end.uniq
  end
end
