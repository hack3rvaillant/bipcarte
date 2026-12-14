class CreateOrderItems < ActiveRecord::Migration[8.1]
  def change
    create_table :order_items do |t|
      t.references :round, null: false, foreign_key: { to_table: :order_rounds }
      t.references :menu_item, null: false, foreign_key: true
      t.string :name_snapshot, null: false
      t.integer :unit_price_cents, null: false
      t.integer :qty, null: false, default: 1
      t.text :note
      t.string :station, null: false, default: "cuisine"
      t.jsonb :options_snapshot, null: false, default: []
      t.timestamps
    end
  end
end
