import { Controller } from "@hotwired/stimulus"

// Afficher / masquer le mot de passe (maquette 07) : confort de saisie uniquement, aucune logique métier.
export default class extends Controller {
  static targets = ["input", "button"]

  toggle() {
    const revealed = this.inputTarget.type === "password"
    this.inputTarget.type = revealed ? "text" : "password"
    this.buttonTarget.textContent = revealed ? "Masquer le mot de passe" : "Afficher le mot de passe"
    this.buttonTarget.setAttribute("aria-pressed", String(revealed))
  }
}
