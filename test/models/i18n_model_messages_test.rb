require "test_helper"

# Garde i18n (COM-94) : les textes affichés portés par les modèles viennent de
# config/locales/fr-FR.yml, et leur contenu français reste strictement identique.
class I18nModelMessagesTest < ActiveSupport::TestCase
  setup do
    @restaurant = Restaurant.create!(name: "Test Resto", slug: "test-i18n-modeles")
    @category = @restaurant.categories.create!(name: "Kebabs")
    @menu_item = @restaurant.menu_items.create!(category: @category, name: "Kebab", price_cents: 850, station: "cuisine")
  end

  test "les validations des modèles gardent leur message français" do
    category = @restaurant.categories.new(name: "")
    assert_not category.valid?
    assert_includes category.errors[:name], "Le nom est obligatoire"

    option = @menu_item.option_groups.create!(name: "Taille", min_sel: 1, max_sel: 1)
      .options.new(name: "", price_delta_cents: 0)
    assert_not option.valid?
    assert_includes option.errors[:name], "doit être rempli"

    group = @menu_item.option_groups.new(name: "Sauce", min_sel: 2, max_sel: 1)
    assert_not group.valid?
    assert_includes group.errors[:max_sel], "doit être supérieur ou égal à min_sel"

    demo = DemoRequest.new(restaurant_name: "", city: "", contact: "", consent: false)
    assert_not demo.valid?
    assert_includes demo.errors[:restaurant_name], "Indiquez le nom de votre restaurant."
    assert_includes demo.errors[:contact], "Indiquez un téléphone ou un e-mail pour que l'on vous recontacte."
    assert_includes demo.errors[:consent], "Merci de cocher la case pour que nous puissions vous recontacter."

    table = @restaurant.tables.new(label: "")
    assert_not table.valid?
    assert_includes table.errors[:label], "doit être rempli(e)"
  end

  test "les validations lisent bien leurs messages dans I18n.t" do
    with_i18n_translation("bipcarte.models.category.name_required", "MARQUEUR CATÉGORIE") do
      category = @restaurant.categories.new(name: "")
      assert_not category.valid?
      assert_includes category.errors[:name], "MARQUEUR CATÉGORIE"
    end

    with_i18n_translation("bipcarte.models.option_group.max_sel_gte_min_sel", "MARQUEUR GROUPE") do
      group = @menu_item.option_groups.new(name: "Sauce", min_sel: 2, max_sel: 1)
      assert_not group.valid?
      assert_includes group.errors[:max_sel], "MARQUEUR GROUPE"
    end
  end

  test "le message complet de validation français reste inchangé" do
    demo = DemoRequest.new(restaurant_name: "Kebab", city: "Bordeaux",
      contact: "pas un contact", consent: true)

    assert_not demo.valid?
    assert_equal [ "Ce contact ne semble pas valide. Indiquez un e-mail (ex. contact@monresto.fr) ou un numéro de téléphone." ],
      demo.errors[:contact]
    assert_includes demo.errors.full_messages,
      "Téléphone ou e-mail Ce contact ne semble pas valide. Indiquez un e-mail (ex. contact@monresto.fr) ou un numéro de téléphone."
  end

  test "les statuts de commande affichés viennent de fr-FR" do
    expected = {
      "received" => "Reçue",
      "preparing" => "En préparation",
      "ready" => "Prête",
      "served" => "Servie"
    }
    assert_equal expected.keys.sort, Order::STATUSES.sort
    expected.each do |status, label|
      assert_equal label, Order.new(status: status).status_label
    end
  end

  test "les libellés affichés des plats et des groupes d'options viennent de fr-FR" do
    assert_equal "Gluten", MenuItem.allergen_labels["gluten"]
    assert_equal "Crustacés", MenuItem.allergen_labels["crustaces"]
    assert_equal "Végétarien", MenuItem.label_names["vegetarien"]
    assert_equal "Sans gluten", MenuItem.label_names["sans_gluten"]

    label = @menu_item.option_groups.create!(name: "Sauces", min_sel: 0, max_sel: 3).constraint_label
    assert_equal "Jusqu'à 3 choix", label

    sans_libelle = Order.new(table: Table.new(label: ""))
    assert_equal "À emporter", sans_libelle.table_label
  end

  test "les messages d'erreur du panier viennent de fr-FR" do
    ligne = CartLine.new(menu_item: @menu_item, quantity: 0)
    assert_not ligne.valid?
    assert_includes ligne.errors[:quantity], "doit être un entier supérieur à 0"

    panier = StaffCart.new(@restaurant, {})
    assert_not panier.add(menu_item_id: @menu_item.id, note: "sans\u0000oignons")
    assert_equal "Note invalide.", panier.error

    assert_not panier.add(menu_item_id: 999_999)
    assert_equal "Plat introuvable.", panier.error
  end

  private
    # Remplacement temporaire de I18n.t pour prouver qu'un message affiché est bien
    # lu dans la locale (et non recopié en dur), avec restauration systématique.
    # Minitest 6 n'embarque plus minitest/mock.
    def with_i18n_translation(key, value)
      singleton = I18n.singleton_class
      original_name = :__bipcarte_original_t
      singleton.alias_method original_name, :t
      singleton.define_method(:t) do |requested_key, *args, **kwargs|
        requested_key.to_s == key ? value : public_send(original_name, requested_key, *args, **kwargs)
      end
      yield
    ensure
      singleton.alias_method :t, original_name
      singleton.remove_method original_name
    end
end
