class AddServiceModeToRestaurants < ActiveRecord::Migration[8.1]
  # Mode de service par établissement (COM-152) : `comptoir` (enlèvement au
  # comptoir, valeur par défaut = comportement actuel) ou `service_table`
  # (le personnel apporte la commande à table). Les deux modes sont exclusifs et
  # la bascule est possible à tout moment ; aucune commande ne fige le mode.
  def change
    add_column :restaurants, :service_mode, :string, null: false, default: "comptoir"
  end
end
