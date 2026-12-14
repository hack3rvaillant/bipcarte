class AddIdempotencyKeyToOrders < ActiveRecord::Migration[8.1]
  # Index unique ajouté sur une table existante : hors transaction pour pouvoir
  # utiliser l'algorithm: :concurrently exigé par strong_migrations.
  disable_ddl_transaction!

  def change
    add_column :orders, :idempotency_key, :string
    add_index :orders, [ :table_id, :idempotency_key ], unique: true,
              where: "idempotency_key IS NOT NULL",
              algorithm: :concurrently,
              name: "index_orders_on_table_and_idempotency_key"
  end
end
