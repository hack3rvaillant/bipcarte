class AddRestaurantToUsers < ActiveRecord::Migration[8.1]
  # Rattache le compte gérant à son restaurant : c'est la source unique du
  # `Current.restaurant` utilisé pour scoper toutes les ressources de l'admin.
  # Colonne nullable pour ne casser aucun compte existant (le seed relie le
  # compte admin au resto « bipcarte »).
  # Index créé en parallèle (strong_migrations) ; la clé étrangère est ajoutée
  # dans une migration séparée.
  disable_ddl_transaction!

  def change
    add_reference :users, :restaurant, null: true, index: { algorithm: :concurrently }
  end
end
