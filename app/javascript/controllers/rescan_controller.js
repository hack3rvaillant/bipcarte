import { Controller } from "@hotwired/stimulus"

// Page 404 table : « Scanner à nouveau ». Un QR code se scanne avec l'appareil photo,
// pas dans la page. On revient donc à l'écran précédent s'il existe (appareil photo,
// autre app) ; sinon (scan direct, history.length <= 1) on affiche un message explicite
// invitant à rouvrir l'appareil photo plutôt qu'un rechargement sans effet.
export default class extends Controller {
  static targets = ["hint"]

  connect() {
    if (window.history.length <= 1) this.showHint()
  }

  again(event) {
    event.preventDefault()
    if (window.history.length > 1) {
      window.history.back()
    } else {
      this.showHint()
    }
  }

  showHint() {
    if (this.hasHintTarget) this.hintTarget.hidden = false
  }
}
