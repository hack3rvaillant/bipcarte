class CreateMenuItems < ActiveRecord::Migration[8.1]
  def change
    create_table :menu_items do |t|
      t.references :restaurant, null: false, foreign_key: true
      t.references :category, null: false, foreign_key: true
      t.string :name, null: false
      t.text :description
      t.integer :price_cents, null: false
      t.string :photo_url
      t.boolean :available, null: false, default: true
      t.integer :kcal
      t.jsonb :labels, null: false, default: []
      t.jsonb :allergens, null: false, default: []
      t.string :station, null: false, default: "cuisine"
      t.integer :position, null: false, default: 0
      t.timestamps
    end
    add_index :menu_items, [ :restaurant_id, :available ]
    add_index :menu_items, [ :category_id, :position ]
  end
end
