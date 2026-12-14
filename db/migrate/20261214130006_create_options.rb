class CreateOptions < ActiveRecord::Migration[8.1]
  def change
    create_table :options do |t|
      t.references :group, null: false, foreign_key: { to_table: :option_groups }
      t.string :name, null: false
      t.integer :price_delta_cents, null: false, default: 0
      t.integer :position, null: false, default: 0
      t.timestamps
    end
  end
end
