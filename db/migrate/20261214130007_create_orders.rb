class CreateOrders < ActiveRecord::Migration[8.1]
  def change
    create_table :orders do |t|
      t.references :restaurant, null: false, foreign_key: true
      t.references :table, null: false, foreign_key: true
      t.integer :ticket_number, null: false
      t.date :ticket_date, null: false
      t.string :status, null: false, default: "received"
      t.timestamps
    end
    add_index :orders, [ :restaurant_id, :ticket_date, :ticket_number ], unique: true, name: "index_orders_on_restaurant_date_ticket"
    add_index :orders, [ :restaurant_id, :created_at ], order: { created_at: :desc }
    add_index :orders, [ :restaurant_id, :status ]
  end
end
