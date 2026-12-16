class AddTrialEndsAtToRestaurants < ActiveRecord::Migration[8.1]
  # NULL = restaurant hors essai (seed `bipcarte`, futurs pilotes) ; une date
  # renseignée borne l'essai de 14 jours ouvert par l'inscription self-service.
  def change
    add_column :restaurants, :trial_ends_at, :datetime
  end
end
