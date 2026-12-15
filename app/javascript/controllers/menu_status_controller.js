import { Controller } from "@hotwired/stimulus"

// États de chargement et d'erreur réseau de la carte client (aucune logique de commande) :
// - erreur de chargement d'une navigation Turbo : bandeau d'erreur + « Réessayer » ;
// - navigation Turbo en cours (> 150 ms) : squelette du design system plutôt qu'un écran figé.
// L'état hors connexion est porté par la bannière réseau globale du layout (COM-67).
export default class extends Controller {
  static targets = ["networkError", "loading"]

  connect() {
    this.onLoading = this.onLoading.bind(this)
    this.onHideLoading = this.onHideLoading.bind(this)
    this.onNetworkError = this.onNetworkError.bind(this)

    document.addEventListener("turbo:before-fetch-request", this.onLoading)
    document.addEventListener("turbo:load", this.onHideLoading)
    document.addEventListener("turbo:render", this.onHideLoading)
    document.addEventListener("turbo:fetch-request-error", this.onNetworkError)
  }

  disconnect() {
    document.removeEventListener("turbo:before-fetch-request", this.onLoading)
    document.removeEventListener("turbo:load", this.onHideLoading)
    document.removeEventListener("turbo:render", this.onHideLoading)
    document.removeEventListener("turbo:fetch-request-error", this.onNetworkError)
    window.clearTimeout(this.loadingTimer)
  }

  onLoading(event) {
    const method = (event.detail?.fetchOptions?.method || "GET").toUpperCase()
    if (method !== "GET" || !this.hasLoadingTarget) return

    window.clearTimeout(this.loadingTimer)
    this.loadingTimer = window.setTimeout(() => {
      this.loadingTarget.hidden = false
      this.element.setAttribute("aria-busy", "true")
    }, 150)
  }

  onHideLoading() {
    window.clearTimeout(this.loadingTimer)
    if (this.hasLoadingTarget) this.loadingTarget.hidden = true
    this.element.removeAttribute("aria-busy")
  }

  onNetworkError() {
    this.onHideLoading()
    if (this.hasNetworkErrorTarget) this.networkErrorTarget.hidden = false
  }

  retry() {
    window.location.reload()
  }
}
