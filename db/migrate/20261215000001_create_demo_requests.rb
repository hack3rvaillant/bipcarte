class CreateDemoRequests < ActiveRecord::Migration[8.1]
  def change
    create_table :demo_requests do |t|
      t.string  :restaurant_name, null: false
      t.string  :city,            null: false
      t.string  :contact,         null: false
      t.text    :message
      t.boolean :consent,         null: false, default: false
      t.timestamps
    end
    add_index :demo_requests, :created_at
  end
end
