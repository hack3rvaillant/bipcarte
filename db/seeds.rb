# Seed idempotent — restaurant fictif « Kebab du Coin » (slug bipcarte)
# Rejouable : `bin/rails db:seed` remet les données du resto fictif à l'état de référence
# sans toucher aux autres restaurants.

RESTAURANT_SLUG = "bipcarte"

CATEGORIES = [
  "Kebabs & Assiettes",
  "Burgers",
  "Wraps & Tacos",
  "Accompagnements",
  "Boissons",
  "Desserts"
].freeze

# name, description, price_cents, kcal, labels, allergens, station, option_groups
# option_groups: { group_name => { required:, min_sel:, max_sel:, options: [[name, delta_cents], ...] } }
# Photos placeholder locales (aucune URL externe) : un visuel par catégorie,
# servi depuis public/menu/*.svg.
CATEGORY_PLACEHOLDERS = {
  "Kebabs & Assiettes" => "/menu/kebabs-assiettes.svg",
  "Burgers" => "/menu/burgers.svg",
  "Wraps & Tacos" => "/menu/wraps-tacos.svg",
  "Accompagnements" => "/menu/accompagnements.svg",
  "Boissons" => "/menu/boissons.svg",
  "Desserts" => "/menu/desserts.svg"
}.freeze

MENU = {
  "Kebabs & Assiettes" => [
    [ "Kebab classique", "Galette ou pain, viande de dinde, salade, tomates, oignons, sauce au choix.", 850, 620, [],
      %w[gluten lait moutarde sesame], "cuisine",
      { "Taille" => { required: true, min_sel: 1, max_sel: 1, options: [ [ "Normal", 0 ], [ "XXL", 250 ] ] },
        "Sauce" => { required: true, min_sel: 1, max_sel: 2, options: [ [ "Blanche", 0 ], [ "Harissa", 0 ], [ "Algérienne", 0 ], [ "Biggy", 50 ], [ "Sans sauce", 0 ] ] },
        "Suppléments" => { required: false, min_sel: 0, max_sel: 3, options: [ [ "Cheddar", 80 ], [ "Feta", 100 ], [ "Oignons frits", 50 ], [ "Extra viande", 200 ] ] } } ],
    [ "Kebab galette", "Galette libanaise garnie de viande de dinde, crudités et sauce.", 850, 590, [],
      %w[gluten lait moutarde sesame], "cuisine",
      { "Sauce" => { required: true, min_sel: 1, max_sel: 2, options: [ [ "Blanche", 0 ], [ "Harissa", 0 ], [ "Algérienne", 0 ], [ "Sans sauce", 0 ] ] },
        "Suppléments" => { required: false, min_sel: 0, max_sel: 2, options: [ [ "Cheddar", 80 ], [ "Oignons frits", 50 ] ] } } ],
    [ "Assiette kebab", "Viande de dinde, frites maison, salade composée, pain et sauce.", 1250, 980, [],
      %w[gluten lait moutarde sesame celeri], "cuisine",
      { "Sauce" => { required: true, min_sel: 1, max_sel: 2, options: [ [ "Blanche", 0 ], [ "Harissa", 0 ], [ "Biggy", 50 ], [ "Sans sauce", 0 ] ] },
        "Accompagnement" => { required: false, min_sel: 0, max_sel: 1, options: [ [ "Frites", 0 ], [ "Riz", 0 ], [ "Semoule", 0 ] ] } } ],
    [ "Assiette mixte", "Dinde, poulet mariné, merguez, frites, salade et sauces.", 1590, 1180, [],
      %w[gluten lait moutarde sesame sulfites], "cuisine",
      { "Sauce" => { required: true, min_sel: 1, max_sel: 2, options: [ [ "Blanche", 0 ], [ "Harissa", 0 ], [ "Biggy", 50 ] ] } } ],
    [ "Kebab végan", "Émincé de pois chiches et courgette rôtie, crudités, sauce vegan.", 950, 510, %w[vegan vegetarien],
      %w[gluten sesame soja], "cuisine",
      { "Sauce" => { required: true, min_sel: 1, max_sel: 1, options: [ [ "Sauce vegan", 0 ], [ "Harissa", 0 ], [ "Sans sauce", 0 ] ] } } ],
    [ "Kebab poulet", "Émincé de poulet mariné aux épices, crudités, sauce au choix.", 950, 640, [],
      %w[gluten lait moutarde], "cuisine",
      { "Sauce" => { required: true, min_sel: 1, max_sel: 2, options: [ [ "Blanche", 0 ], [ "Curry", 0 ], [ "Harissa", 0 ], [ "Sans sauce", 0 ] ] },
        "Suppléments" => { required: false, min_sel: 0, max_sel: 2, options: [ [ "Cheddar", 80 ], [ "Extra viande", 200 ] ] } } ]
  ],
  "Burgers" => [
    [ "Cheeseburger", "Steak haché, cheddar, salade, tomate, oignons, sauce burger.", 750, 680, [],
      %w[gluten oeufs lait moutarde sesame], "cuisine",
      { "Cuisson" => { required: true, min_sel: 1, max_sel: 1, options: [ [ "À point", 0 ], [ "Bien cuit", 0 ] ] },
        "Suppléments" => { required: false, min_sel: 0, max_sel: 3, options: [ [ "Bacon de dinde", 100 ], [ "Cheddar", 80 ], [ "Oignons frits", 50 ] ] },
        "Menu" => { required: false, min_sel: 0, max_sel: 1, options: [ [ "Sans menu", 0 ], [ "Frites + boisson", 350 ] ] } } ],
    [ "Double cheeseburger", "Deux steaks hachés, double cheddar, crudités, sauce burger.", 1050, 920, [],
      %w[gluten oeufs lait moutarde sesame], "cuisine",
      { "Cuisson" => { required: true, min_sel: 1, max_sel: 1, options: [ [ "À point", 0 ], [ "Bien cuit", 0 ] ] },
        "Menu" => { required: false, min_sel: 0, max_sel: 1, options: [ [ "Sans menu", 0 ], [ "Frites + boisson", 350 ] ] } } ],
    [ "Chicken burger", "Filet de poulet pané, salade, tomate, sauce miel-moutarde.", 850, 720, [],
      %w[gluten oeufs lait moutarde], "cuisine",
      { "Menu" => { required: false, min_sel: 0, max_sel: 1, options: [ [ "Sans menu", 0 ], [ "Frites + boisson", 350 ] ] } } ],
    [ "Burger végétarien", "Galette de légumes, cheddar, salade, tomate, sauce yaourt.", 850, 580, %w[vegetarien],
      %w[gluten oeufs lait moutarde], "cuisine",
      { "Suppléments" => { required: false, min_sel: 0, max_sel: 2, options: [ [ "Avocat", 120 ], [ "Cheddar", 80 ] ] } } ],
    [ "Burger halal bacon", "Steak haché, bacon de dinde halal, cheddar, sauce barbecue.", 995, 780, %w[halal],
      %w[gluten oeufs lait moutarde sulfites], "cuisine",
      { "Cuisson" => { required: true, min_sel: 1, max_sel: 1, options: [ [ "À point", 0 ], [ "Bien cuit", 0 ] ] } } ]
  ],
  "Wraps & Tacos" => [
    [ "Wrap poulet grillé", "Galette de blé, poulet grillé, crudités, sauce césar.", 850, 560, [],
      %w[gluten oeufs lait poissons moutarde], "cuisine",
      { "Sauce" => { required: true, min_sel: 1, max_sel: 1, options: [ [ "César", 0 ], [ "Blanche", 0 ], [ "Harissa", 0 ] ] } } ],
    [ "Wrap falafel", "Galette de blé, falafels maison, crudités, sauce tahini.", 850, 610, %w[vegan vegetarien],
      %w[gluten sesame], "cuisine",
      { "Sauce" => { required: true, min_sel: 1, max_sel: 1, options: [ [ "Tahini", 0 ], [ "Harissa", 0 ], [ "Sans sauce", 0 ] ] } } ],
    [ "Tacos 1 viande", "Galette grillée, viande au choix, frites, cheddar, sauce.", 850, 760, [],
      %w[gluten lait moutarde], "cuisine",
      { "Viande" => { required: true, min_sel: 1, max_sel: 1, options: [ [ "Dinde", 0 ], [ "Poulet", 0 ], [ "Merguez", 100 ], [ "Steak haché", 150 ] ] },
        "Sauce" => { required: true, min_sel: 1, max_sel: 1, options: [ [ "Blanche", 0 ], [ "Biggy", 50 ], [ "Algérienne", 0 ] ] } } ],
    [ "Tacos 2 viandes", "Galette grillée, deux viandes, frites, cheddar, sauce.", 1050, 940, [],
      %w[gluten lait moutarde], "cuisine",
      { "Viande" => { required: true, min_sel: 2, max_sel: 2, options: [ [ "Dinde", 0 ], [ "Poulet", 0 ], [ "Merguez", 100 ], [ "Steak haché", 150 ] ] },
        "Sauce" => { required: true, min_sel: 1, max_sel: 1, options: [ [ "Blanche", 0 ], [ "Biggy", 50 ], [ "Algérienne", 0 ] ] } } ]
  ],
  "Accompagnements" => [
    [ "Frites maison", "Frites fraîches coupées maison, sel de Guérande.", 350, 320, %w[vegan vegetarien],
      [], "cuisine",
      { "Taille" => { required: true, min_sel: 1, max_sel: 1, options: [ [ "Moyenne", 0 ], [ "Grande", 100 ] ] },
        "Sauce" => { required: false, min_sel: 0, max_sel: 1, options: [ [ "Mayonnaise", 0 ], [ "Ketchup", 0 ], [ "Biggy", 50 ], [ "Harissa", 0 ] ] } } ],
    [ "Beignets de calamars", "Six anneaux de calamar panés, sauce citronnée.", 750, 460, [],
      %w[gluten mollusques oeufs], "cuisine",
      { "Sauce" => { required: false, min_sel: 0, max_sel: 1, options: [ [ "Mayonnaise", 0 ], [ "Ketchup", 0 ], [ "Biggy", 50 ] ] } } ],
    [ "Tenders de poulet", "Cinq tenders de poulet panés, sauce au choix.", 650, 520, [],
      %w[gluten oeufs lait moutarde arachides], "cuisine",
      { "Sauce" => { required: true, min_sel: 1, max_sel: 1, options: [ [ "Curry", 0 ], [ "Miel-moutarde", 0 ], [ "Barbecue", 0 ], [ "Satay cacahuète", 100 ] ] } } ],
    [ "Salade fraîcheur aux crevettes", "Salade verte, tomates, concombre, maïs, crevettes roses, vinaigrette.", 750, 320, %w[sans_gluten],
      %w[crustaces moutarde celeri], "cuisine", {} ]
  ],
  "Boissons" => [
    [ "Coca-Cola 33 cl", "Canette fraîche 33 cl.", 250, 139, %w[vegan vegetarien sans_gluten], [], "bar", {} ],
    [ "Eau minérale 50 cl", "Bouteille d'eau plate 50 cl.", 200, 0, %w[vegan vegetarien sans_gluten], [], "bar", {} ],
    [ "Milkshake vanille", "Milkshake onctueux à la vanille de Madagascar.", 450, 380, %w[vegetarien],
      %w[lait], "bar",
      { "Parfum" => { required: true, min_sel: 1, max_sel: 1, options: [ [ "Vanille", 0 ], [ "Chocolat", 0 ], [ "Fraise", 0 ], [ "Oreo", 50 ] ] } } ]
  ],
  "Desserts" => [
    [ "Baklava", "Trois pièces de baklava aux pistaches et sirop de miel.", 350, 410, %w[vegetarien],
      %w[gluten fruits_a_coque lait], "cuisine", {} ],
    [ "Tiramisu maison", "Tiramisu au café et cacao, préparé sur place.", 450, 420, %w[vegetarien],
      %w[gluten oeufs lait], "cuisine", {} ],
    [ "Mousse au chocolat", "Mousse au chocolat noir 70 % (pot 12 cl).", 350, 310, %w[vegan vegetarien sans_gluten],
      %w[soja lupin], "bar", {} ]
  ]
}.freeze

ActiveRecord::Base.transaction do
  restaurant = Restaurant.find_or_initialize_by(slug: RESTAURANT_SLUG)
  restaurant.update!(name: "Kebab du Coin", logo_url: nil)

  # 10 tables
  labels = (1..10).map { |n| "Table #{n}" }
  labels.each do |label|
    table = restaurant.tables.find_or_initialize_by(label: label)
    table.active = true
    table.save!
  end
  restaurant.tables.where.not(label: labels).update_all(active: false)

  # Carte : catégories, plats, groupes d'options, options
  MENU.each_with_index do |(category_name, items), category_index|
    category = restaurant.categories.find_or_initialize_by(name: category_name)
    category.update!(position: category_index)

    items.each_with_index do |(name, description, price_cents, kcal, labels_list, allergens, station, groups), item_index|
      item = restaurant.menu_items.find_or_initialize_by(name: name, category: category)
      item.assign_attributes(
        description: description,
        price_cents: price_cents,
        kcal: kcal,
        labels: labels_list,
        allergens: allergens,
        station: station,
        photo_url: CATEGORY_PLACEHOLDERS.fetch(category_name),
        available: true,
        position: item_index
      )
      item.save!

      groups.each_with_index do |(group_name, attrs), group_index|
        group = item.option_groups.find_or_initialize_by(name: group_name)
        group.assign_attributes(
          required: attrs[:required],
          min_sel: attrs[:min_sel],
          max_sel: attrs[:max_sel],
          position: group_index
        )
        group.save!

        attrs[:options].each_with_index do |(option_name, delta), option_index|
          option = group.options.find_or_initialize_by(name: option_name)
          option.assign_attributes(price_delta_cents: delta, position: option_index)
          option.save!
        end
        group.options.where.not(name: attrs[:options].map(&:first)).destroy_all
      end
      item.option_groups.where.not(name: groups.keys).destroy_all
    end

    category.menu_items.where.not(name: items.map(&:first)).update_all(available: false)
  end
  restaurant.categories.where.not(name: MENU.keys).destroy_all

  puts "Seed Bipcarte : #{restaurant.name} (#{restaurant.slug}) — " \
       "#{restaurant.tables.count} tables, #{restaurant.categories.count} catégories, " \
       "#{restaurant.menu_items.count} plats, " \
       "#{OptionGroup.joins(:menu_item).where(menu_items: { restaurant_id: restaurant.id }).count} groupes d'options."
end

# Compte gérant unique (MVP : 1 compte admin par resto) — seed idempotent.
# Le mot de passe a pour unique source de vérité ENV["ADMIN_PASSWORD"] : le seed
# l'ÉCRASE à chaque exécution (comportement voulu, rejouable).
# En dev/test, défaut documenté dans le README (aucun secret réel n'est commité) ;
# hors dev/test, ADMIN_PASSWORD obligatoire et différent du défaut (voir AdminSeedPassword).
admin_email = "admin@bipcarte.fr"
admin_password = AdminSeedPassword.resolve

admin_user = User.find_or_initialize_by(email_address: admin_email)
admin_user.update!(password: admin_password, password_confirmation: admin_password,
                   restaurant: Restaurant.find_by!(slug: RESTAURANT_SLUG))
puts "Compte admin : #{admin_user.email_address} (mot de passe : ENV ADMIN_PASSWORD)."

# Démo (dev + staging uniquement, jamais la prod) : commandes fictives dans tous
# les statuts pour peupler /kitchen et /display, et une rupture « épuisé » (F28).
# Activation : SEED_DEMO_ORDERS=true (config/deploy.staging.yml) ou dev par défaut ;
# voir DemoOrdersSeeder.enabled? (garde production).
restaurant = Restaurant.find_by!(slug: RESTAURANT_SLUG)
if DemoOrdersSeeder.enabled?
  DemoOrdersSeeder.mark_sold_out(restaurant)
  demo_order_count = DemoOrdersSeeder.call(restaurant: restaurant)
  statuses = DemoOrdersSeeder.demo_orders_for(restaurant).order(:ticket_number).pluck(:status)
  puts "Démo : #{demo_order_count} commandes (#{statuses.join(', ')}) — " \
       "rupture « #{DemoOrdersSeeder::SOLD_OUT_ITEM_NAME} » épuisé."
end

# Vérifie que les 14 allergènes INCO ont au moins un plat de référence dans la carte.
missing = MenuItem::ALLERGENS - MenuItem.where(restaurant: Restaurant.find_by(slug: RESTAURANT_SLUG)).pluck(:allergens).flatten.uniq
puts "Allergènes INCO sans plat associé : #{missing.join(', ')}" if missing.any?
