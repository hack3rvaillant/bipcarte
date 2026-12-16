import { Controller } from "@hotwired/stimulus"

// Bascule d'affichage du mot de passe (COM-57) : évite les fautes de frappe
// sans ajouter de fonctionnalité d'authentification. État exposé par aria-pressed.
// Les libellés viennent de la locale via des valeurs Stimulus (garde-fou i18n COM-97).
export default class extends Controller {
  static targets = ["input", "toggle"]
  static values = { showLabel: String, hideLabel: String }

  toggle() {
    const shown = this.inputTarget.type === "password"
    this.inputTarget.type = shown ? "text" : "password"
    this.toggleTarget.setAttribute("aria-pressed", shown ? "true" : "false")
    this.toggleTarget.textContent = shown ? this.hideLabelValue : this.showLabelValue
  }
}
