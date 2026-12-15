import { Controller } from "@hotwired/stimulus"

// Repli polling de /display (F19) : si le WebSocket Turbo Streams n'est pas connecté
// (Solid Cable indisponible), l'écran se recharge toutes les ~4 s (≤ 5 s).
export default class extends Controller {
  static values = { interval: Number, url: String }

  connect() {
    this.timer = setInterval(() => this.checkConnection(), this.intervalValue || 3000)
  }

  disconnect() {
    clearInterval(this.timer)
  }

  checkConnection() {
    if (document.visibilityState === "hidden") return

    const source = this.element.querySelector("turbo-cable-stream-source")
    if (source && source.hasAttribute("connected")) return

    window.location.reload()
  }
}
