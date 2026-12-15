import { Controller } from "@hotwired/stimulus"

// État de chargement du bouton de soumission (COM-57) : au premier envoi,
// fige le bouton et remplace son libellé pour empêcher un double clic.
export default class extends Controller {
  static targets = ["button"]

  connect() {
    this.submitted = false
  }

  lock() {
    if (!this.hasButtonTarget || this.submitted) return

    this.submitted = true
    this.buttonTarget.disabled = true
    this.buttonTarget.setAttribute("aria-busy", "true")
    const label = this.buttonTarget.querySelector("span")
    if (label) {
      label.textContent = this.data.get("label") || "Connexion…"
    } else {
      this.buttonTarget.textContent = this.data.get("label") || "Connexion…"
    }
  }
}
