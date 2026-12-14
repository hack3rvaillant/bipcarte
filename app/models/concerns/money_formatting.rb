# Formatage monétaire partagé (modèles et vues) : tous les montants sont en centimes TTC.
module MoneyFormatting
  module_function

  # 850 → « 8,50 € » (format français, virgule décimale, espace avant l'euro).
  def cents_to_euros(cents)
    format("%d,%02d €", cents / 100, cents % 100)
  end
end
