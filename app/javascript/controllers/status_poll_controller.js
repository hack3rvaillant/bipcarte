import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Repli polling (≤ 5 s) de l'écran d'import pendant l'analyse : en plus des
// Turbo Streams, recharge la page tant que le statut est pending/processing.
export default class extends Controller {
  static values = { interval: Number, url: String }

  connect() {
    this.timer = setTimeout(() => {
      Turbo.visit(this.urlValue, { action: "replace" })
    }, this.intervalValue || 3000)
  }

  disconnect() {
    clearTimeout(this.timer)
  }
}
