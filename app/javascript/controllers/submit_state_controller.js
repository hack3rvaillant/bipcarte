import { Controller } from "@hotwired/stimulus"

// État de chargement du bouton de soumission (COM-57) : au premier envoi,
// fige le bouton et remplace son libellé pour empêcher un double clic.
// Le libellé vient de la locale via une valeur Stimulus (garde-fou i18n COM-97).
// En cas d'échec Turbo (réseau coupé, 4xx/5xx), le bouton est réarmé.
export default class extends Controller {
  static targets = ["button"]
  static values = { label: String }

  connect() {
    this.submitted = false
    this.handleSubmitEnd = this.handleSubmitEnd.bind(this)
    this.element.addEventListener("turbo:submit-end", this.handleSubmitEnd)
  }

  disconnect() {
    this.element.removeEventListener("turbo:submit-end", this.handleSubmitEnd)
  }

  lock() {
    if (!this.hasButtonTarget || this.submitted) return

    this.submitted = true
    this.originalLabel = this.labelElement().textContent
    this.buttonTarget.disabled = true
    this.buttonTarget.setAttribute("aria-busy", "true")
    if (this.labelValue) this.labelElement().textContent = this.labelValue
  }

  handleSubmitEnd(event) {
    if (event.detail.success || !this.hasButtonTarget) return

    this.submitted = false
    this.buttonTarget.disabled = false
    this.buttonTarget.removeAttribute("aria-busy")
    if (this.originalLabel !== undefined) this.labelElement().textContent = this.originalLabel
  }

  labelElement() {
    return this.buttonTarget.querySelector("span") || this.buttonTarget
  }
}
