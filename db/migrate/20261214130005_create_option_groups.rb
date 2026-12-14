class CreateOptionGroups < ActiveRecord::Migration[8.1]
  def change
    create_table :option_groups do |t|
      t.references :menu_item, null: false, foreign_key: true
      t.string :name, null: false
      t.boolean :required, null: false, default: false
      t.integer :min_sel, null: false, default: 0
      t.integer :max_sel, null: false, default: 1
      t.integer :position, null: false, default: 0
      t.timestamps
    end
  end
end
