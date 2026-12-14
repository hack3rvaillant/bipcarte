class CreateMenuImports < ActiveRecord::Migration[8.1]
  def change
    create_table :menu_imports do |t|
      t.references :restaurant, null: false, foreign_key: true
      t.string :status, null: false, default: "pending"
      t.jsonb :draft, null: false, default: {}
      t.integer :attempts, null: false, default: 0
      t.string :error_code
      t.string :error_message

      t.timestamps
    end

    add_index :menu_imports, [ :restaurant_id, :created_at ]
  end
end
