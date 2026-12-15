require "test_helper"

# Garde i18n (COM-94) : les textes affichés portés par les modèles viennent de
# config/locales/fr-FR.yml, et leur contenu français reste strictement identique.
class I18nModelMessagesTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Test Resto", slug: "test-i18n-modeles")
    @category = @restaurant.categories.create!(name: "Kebabs")
    @menu_item = @restaurant.menu_items.create!(category: @category, name: "Kebab", price_cents: 850, station: "cuisine")
  end

  test "les validations des modèles viennent de fr-FR" do
    category = @restaurant.categories.new(name: "")
    assert_not category.valid?
    assert_includes category.errors[:name], I18n.t("bipcarte.models.category.name_required")

    option = @menu_item.option_groups.create!(name: "Taille", min_sel: 1, max_sel: 1)
      .options.new(name: "", price_delta_cents: 0)
    assert_not option.valid?
    assert_includes option.errors[:name], I18n.t("bipcarte.models.option.name_required")

    group = @menu_item.option_groups.new(name: "Sauce", min_sel: 2, max_sel: 1)
    assert_not group.valid?
    assert_includes group.errors[:max_sel], I18n.t("bipcarte.models.option_group.max_sel_gte_min_sel")

    demo = DemoRequest.new(restaurant_name: "", city: "", contact: "", consent: false)
    assert_not demo.valid?
    assert_includes demo.errors[:restaurant_name], I18n.t("bipcarte.models.demo_request.restaurant_name_required")

    table = @restaurant.tables.new(label: "")
    assert_not table.valid?
    assert_includes table.errors[:label], I18n.t("errors.messages.blank")
  end

  test "le message complet de validation français reste inchangé" do
    demo = DemoRequest.new(restaurant_name: "Kebab", city: "Bordeaux",
      contact: "pas un contact", consent: true)

    assert_not demo.valid?
    assert_equal [ I18n.t("bipcarte.models.demo_request.contact_invalid") ], demo.errors[:contact]
    assert_includes demo.errors.full_messages,
      "Téléphone ou e-mail #{I18n.t("bipcarte.models.demo_request.contact_invalid")}"
    assert_includes demo.errors.full_messages,
      "Téléphone ou e-mail Ce contact ne semble pas valide. Indiquez un e-mail (ex. contact@monresto.fr) ou un numéro de téléphone."
  end

  test "les statuts de commande affichés viennent de fr-FR" do
    Order::STATUSES.each do |status|
      assert_equal I18n.t("bipcarte.orders.statuses.#{status}"),
        Order.new(status: status).status_label
    end

    assert_equal "Reçue", I18n.t("bipcarte.orders.statuses.received")
    assert_equal "En préparation", I18n.t("bipcarte.orders.statuses.preparing")
    assert_equal "Prête", I18n.t("bipcarte.orders.statuses.ready")
    assert_equal "Servie", I18n.t("bipcarte.orders.statuses.served")
  end

  test "les libellés affichés des plats et des groupes d'options viennent de fr-FR" do
    assert_equal I18n.t("bipcarte.models.menu_item.allergens.gluten"), MenuItem.allergen_labels["gluten"]
    assert_equal I18n.t("bipcarte.models.menu_item.labels.vegetarien"), MenuItem.label_names["vegetarien"]

    label = @menu_item.option_groups.create!(name: "Sauces", min_sel: 0, max_sel: 3).constraint_label
    assert_equal I18n.t("bipcarte.models.option_group.constraints.up_to", count: 3), label
    assert_equal "Jusqu'à 3 choix", label

    sans_libelle = Order.new(table: Table.new(label: ""))
    assert_equal I18n.t("bipcarte.orders.takeaway"), sans_libelle.table_label
    assert_equal "À emporter", sans_libelle.table_label
  end

  test "les messages d'erreur du panier viennent de fr-FR" do
    ligne = CartLine.new(menu_item: @menu_item, quantity: 0)
    assert_not ligne.valid?
    assert_includes ligne.errors[:quantity], I18n.t("bipcarte.models.cart_line.quantity_invalid")

    panier = StaffCart.new(@restaurant, {})
    assert_not panier.add(menu_item_id: @menu_item.id, note: "sans\u0000oignons")
    assert_equal I18n.t("bipcarte.models.staff_cart.invalid_note"), panier.error
    assert_equal "Note invalide.", panier.error

    assert_not panier.add(menu_item_id: 999_999)
    assert_equal I18n.t("bipcarte.models.staff_cart.menu_item_not_found"), panier.error
  end
end
