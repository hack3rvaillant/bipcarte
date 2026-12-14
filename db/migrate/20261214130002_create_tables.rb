class CreateTables < ActiveRecord::Migration[8.1]
  def change
    create_table :tables do |t|
      t.references :restaurant, null: false, foreign_key: true
      t.string :label, null: false
      t.string :token, null: false
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :tables, :token, unique: true
    add_index :tables, [ :restaurant_id, :label ], unique: true
  end
end
