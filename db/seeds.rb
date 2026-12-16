# Seed idempotent — restaurant fictif « Kebab du Coin » (slug bipcarte)
# Rejouable : `bin/rails db:seed` remet les données du resto fictif à l'état de référence
# sans toucher aux autres restaurants.

RESTAURANT_SLUG = "bipcarte"

ActiveRecord::Base.transaction do
  restaurant = Restaurant.find_or_initialize_by(slug: RESTAURANT_SLUG)
  restaurant.update!(name: "Kebab du Coin", logo_url: nil)

  # 10 tables
  labels = DemoMenuData::TABLE_LABELS
  labels.each do |label|
    table = restaurant.tables.find_or_initialize_by(label: label)
    table.active = true
    table.save!
  end
  restaurant.tables.where.not(label: labels).update_all(active: false)

  # Carte : catégories, plats, groupes d'options, options
  DemoMenuData::MENU.each_with_index do |(category_name, items), category_index|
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
        photo_url: DemoMenuData::CATEGORY_PLACEHOLDERS.fetch(category_name),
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
  restaurant.categories.where.not(name: DemoMenuData::MENU.keys).destroy_all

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
