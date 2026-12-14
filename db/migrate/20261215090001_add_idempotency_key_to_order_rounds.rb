class AddIdempotencyKeyToOrderRounds < ActiveRecord::Migration[8.1]
  # F07 : l'ajout d'un tour est idempotent (double-tap). Index unique ajouté sur une
  # table existante : hors transaction pour utiliser algorithm: :concurrently
  # (exigé par strong_migrations).
  disable_ddl_transaction!

  def change
    add_column :order_rounds, :idempotency_key, :string
    add_index :order_rounds, [ :order_id, :idempotency_key ], unique: true,
              where: "idempotency_key IS NOT NULL",
              algorithm: :concurrently,
              name: "index_order_rounds_on_order_and_idempotency_key"
  end
end
