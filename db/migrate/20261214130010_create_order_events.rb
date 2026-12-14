class CreateOrderEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :order_events do |t|
      t.references :order, null: false, foreign_key: true
      t.string :from_status
      t.string :to_status, null: false
      t.string :actor
      t.datetime :created_at, null: false
    end
    add_index :order_events, [ :order_id, :created_at ]
  end
end
