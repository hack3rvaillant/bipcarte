# Seed de démonstration (dev + staging uniquement, jamais la production) :
# commandes fictives dans tous les statuts pour peupler /kitchen et /display.
# - tour 2 (F07) sur une table,
# - options/suppléments + notes (F05),
# - postes cuisine + bar (F23),
# - aucun identifiant client (pas de PII : ni nom, ni téléphone, ni e-mail).
#
# Les commandes de démo sont marquées par l'acteur OrderEvent::ACTOR dans leur
# historique : rejouer la seed supprime uniquement ces commandes puis les recrée
# pour la date du jour (idempotent, aucun doublon, aucune commande réelle touchée).
class DemoOrdersSeeder
  ACTOR = "seed-demo"
  # Plat volontairement passé « épuisé » (rupture F28) pour démontrer l'interrupteur.
  SOLD_OUT_ITEM_NAME = "Baklava"

  STATUS_HISTORIES = {
    "received" => %w[received],
    "preparing" => %w[received preparing],
    "ready" => %w[received preparing ready],
    "served" => %w[received preparing ready served]
  }.freeze

  # options: [[nom du groupe, nom de l'option], ...]
  DEMO_ORDERS = [
    {
      table: "Table 1", status: "received", minutes_ago: 4,
      rounds: [
        [
          { item: "Kebab classique", qty: 1, note: "Sans oignons",
            options: [ %w[Taille Normal], %w[Sauce Blanche], %w[Suppléments Cheddar] ] },
          { item: "Coca-Cola 33 cl", qty: 1 }
        ]
      ]
    },
    {
      table: "Table 2", status: "preparing", minutes_ago: 12,
      rounds: [
        [
          { item: "Cheeseburger", qty: 1, note: "Sans salade",
            options: [ %w[Cuisson À\ point], %w[Suppléments Cheddar], %w[Menu Frites\ +\ boisson] ] },
          { item: "Frites maison", qty: 1, options: [ %w[Taille Grande], %w[Sauce Biggy] ] }
        ],
        [
          { item: "Milkshake vanille", qty: 1, options: [ %w[Parfum Chocolat] ] },
          { item: "Eau minérale 50 cl", qty: 1 }
        ]
      ]
    },
    {
      table: "Table 3", status: "ready", minutes_ago: 20,
      rounds: [
        [
          { item: "Wrap falafel", qty: 1, options: [ %w[Sauce Tahini] ] },
          { item: "Eau minérale 50 cl", qty: 1 }
        ]
      ]
    },
    {
      table: "Table 4", status: "served", minutes_ago: 38,
      rounds: [
        [
          { item: "Assiette kebab", qty: 1,
            options: [ %w[Sauce Harissa], %w[Accompagnement Frites] ] },
          { item: "Tenders de poulet", qty: 1, options: [ %w[Sauce Curry] ] },
          { item: "Mousse au chocolat", qty: 1 }
        ]
      ]
    }
  ].freeze

  # Activation explicite par SEED_DEMO_ORDERS, ou par défaut en développement.
  # La production n'est autorisée que si le marqueur staging est présent ET
  # SEED_DEMO_ORDERS=true (config/deploy.staging.yml) : jamais en prod réelle.
  def self.enabled?(env: ENV, environment: Rails.env)
    explicit = env["SEED_DEMO_ORDERS"].to_s.strip
    return false if explicit == "false"

    if environment.to_s == "production"
      env["STAGING_PROTECTED"] == "true" && explicit == "true"
    else
      explicit == "true" || %w[development staging].include?(environment.to_s)
    end
  end

  # La tâche de réinitialisation est réservée au dev/staging (staging = production
  # avec STAGING_PROTECTED=true).
  def self.reset_allowed?(env: ENV, environment: Rails.env)
    environment.to_s != "production" || env["STAGING_PROTECTED"] == "true"
  end

  def self.call(restaurant:, date: Date.current, now: Time.current)
    new(restaurant: restaurant, date: date, now: now).call
  end

  def self.mark_sold_out(restaurant)
    item = restaurant.menu_items.find_by(name: SOLD_OUT_ITEM_NAME)
    item&.update!(available: false)
  end

  def self.demo_orders_for(restaurant)
    Order.where(restaurant_id: restaurant.id)
      .where(id: OrderEvent.where(actor: ACTOR).select(:order_id))
  end

  def initialize(restaurant:, date:, now:)
    @restaurant = restaurant
    @date = date
    @now = now
  end

  # Supprime les commandes de démo existantes puis les recrée pour la date du jour.
  # Retourne le nombre de commandes créées.
  def call
    ActiveRecord::Base.transaction do
      destroy_demo_orders
      DEMO_ORDERS.each { |spec| create_order(spec) }
    end
    DEMO_ORDERS.size
  end

  private

    def destroy_demo_orders
      self.class.demo_orders_for(@restaurant).find_each(&:destroy!)
    end

    def create_order(spec)
      created_at = @now - spec.fetch(:minutes_ago).minutes
      order = @restaurant.orders.create!(
        table: @restaurant.tables.find_by!(label: spec.fetch(:table)),
        status: "received",
        ticket_date: @date,
        created_at: created_at,
        updated_at: created_at
      )

      spec.fetch(:rounds).each do |lines|
        round = order.order_rounds.create!
        lines.each { |line| create_order_item(round, line) }
      end

      record_status_history(order, spec.fetch(:status), created_at)
      order.update_columns(status: spec.fetch(:status), updated_at: created_at)
      order
    end

    def create_order_item(round, line)
      menu_item = @restaurant.menu_items.find_by!(name: line.fetch(:item))
      selected_options = Array(line[:options]).map do |group_name, option_name|
        menu_item.option_groups.find_by!(name: group_name).options.find_by!(name: option_name)
      end

      round.order_items.create!(
        menu_item: menu_item,
        name_snapshot: menu_item.name,
        unit_price_cents: menu_item.price_cents + selected_options.sum(&:price_delta_cents),
        qty: line.fetch(:qty, 1),
        note: line[:note].presence,
        station: menu_item.station,
        options_snapshot: selected_options.map do |option|
          {
            "group_name" => option.group.name,
            "name" => option.name,
            "price_delta_cents" => option.price_delta_cents
          }
        end
      )
    end

    def record_status_history(order, final_status, created_at)
      STATUS_HISTORIES.fetch(final_status).each_with_index do |to_status, index|
        history = STATUS_HISTORIES.fetch(final_status)
        order.order_events.create!(
          from_status: index.zero? ? nil : history[index - 1],
          to_status: to_status,
          actor: ACTOR,
          created_at: created_at + index.minutes
        )
      end
    end
end
