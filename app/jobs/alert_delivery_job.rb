# Livraison asynchrone des alertes ops (Solid Queue), utilisée quand l'appelant
# passe `AlertNotifier.notify(..., async: true)` pour ne pas bloquer sa requête.
class AlertDeliveryJob < ApplicationJob
  queue_as :default

  def perform(title:, body: "", severity: "warning", source: "app")
    AlertNotifier.notify(title: title, body: body, severity: severity, source: source)
  end
end
