# Panier côté client — logique de RÉFÉRENCE (voir CartLine).
# T-08 recalculera le total serveur à partir de cette classe avant de créer la commande (F06).
class Cart
  attr_reader :lines

  def initialize(lines = [])
    @lines = Array(lines)
  end

  def valid?
    lines.all?(&:valid?)
  end

  # Total TTC : somme des lignes. L'appelant doit vérifier `valid?` avant de l'utiliser
  # (une ligne invalide n'a pas de prix fiable).
  def total_cents
    lines.sum(&:total_cents)
  end

  def total_label
    MoneyFormatting.cents_to_euros(total_cents)
  end
end
