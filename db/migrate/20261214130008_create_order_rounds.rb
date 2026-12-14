class CreateOrderRounds < ActiveRecord::Migration[8.1]
  def change
    create_table :order_rounds do |t|
      t.references :order, null: false, foreign_key: true
      t.integer :round_number, null: false, default: 1
      t.datetime :created_at, null: false
    end
    add_index :order_rounds, [ :order_id, :round_number ], unique: true
  end
end
