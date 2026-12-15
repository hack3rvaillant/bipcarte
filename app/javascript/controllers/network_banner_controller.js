import { Controller } from "@hotwired/stimulus"

// Bannière réseau partagée (COM-67) : affiche l'avertissement hors connexion,
// conserve le contenu affiché et propose de recharger la page.
export default class extends Controller {
  static targets = ["banner", "message"]

  connect() {
    this.update = this.update.bind(this)
    window.addEventListener("online", this.update)
    window.addEventListener("offline", this.update)
    this.update()
  }

  disconnect() {
    window.removeEventListener("online", this.update)
    window.removeEventListener("offline", this.update)
  }

  update() {
    const offline = navigator.onLine === false
    this.bannerTarget.hidden = !offline
    if (this.hasMessageTarget) {
      this.messageTarget.textContent = offline
        ? "Vos données restent affichées. Vérifiez votre réseau puis réessayez."
        : "Connexion rétablie."
    }
  }

  retry() {
    window.location.reload()
  }
}
