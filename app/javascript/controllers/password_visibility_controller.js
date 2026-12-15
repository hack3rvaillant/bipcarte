import { Controller } from "@hotwired/stimulus"

// Bascule d'affichage du mot de passe (COM-57) : évite les fautes de frappe
// sans ajouter de fonctionnalité d'authentification. État exposé par aria-pressed.
export default class extends Controller {
  static targets = ["input", "toggle"]

  toggle() {
    const shown = this.inputTarget.type === "password"
    this.inputTarget.type = shown ? "text" : "password"
    this.toggleTarget.setAttribute("aria-pressed", shown ? "true" : "false")
    this.toggleTarget.textContent = shown ? "Masquer le mot de passe" : "Afficher le mot de passe"
  }
}
