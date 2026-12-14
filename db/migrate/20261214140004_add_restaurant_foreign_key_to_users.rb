class AddRestaurantForeignKeyToUsers < ActiveRecord::Migration[8.1]
  # Clé étrangère ajoutée puis validée séparément : aucune écriture bloquée
  # longtemps sur `users` (strong_migrations).
  disable_ddl_transaction!

  def change
    add_foreign_key :users, :restaurants, validate: false
    validate_foreign_key :users, :restaurants
  end
end
