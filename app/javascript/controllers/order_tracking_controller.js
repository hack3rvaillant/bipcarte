import { Controller } from "@hotwired/stimulus"

// Suivi client (COM-53) : états de chargement et de coupure réseau.
// - squelette affiché pendant un rechargement de la page de suivi (Turbo) ;
// - bannière « Connexion perdue » + bouton « Réessayer » hors ligne ou si une
//   requête Turbo échoue ; la dernière valeur affichée reste à l'écran.
export default class extends Controller {
  static targets = ["content", "skeleton", "networkBanner"]

  connect() {
    this.beforeVisit = (event) => this.showSkeletonIfSamePage(event)
    this.fetchError = () => this.showNetworkBanner()
    this.offline = () => this.showNetworkBanner()
    this.online = () => {
      this.hideNetworkBanner()
      this.retry()
    }

    document.addEventListener("turbo:before-visit", this.beforeVisit)
    document.addEventListener("turbo:fetch-request-error", this.fetchError)
    window.addEventListener("offline", this.offline)
    window.addEventListener("online", this.online)

    if (navigator.onLine === false) this.showNetworkBanner()
  }

  disconnect() {
    document.removeEventListener("turbo:before-visit", this.beforeVisit)
    document.removeEventListener("turbo:fetch-request-error", this.fetchError)
    window.removeEventListener("offline", this.offline)
    window.removeEventListener("online", this.online)
  }

  retry() {
    window.location.reload()
  }

  showSkeletonIfSamePage(event) {
    const destination = this.destinationUrl(event)
    if (!destination || destination.pathname !== window.location.pathname) return
    if (this.hasSkeletonTarget) this.skeletonTarget.hidden = false
    if (this.hasContentTarget) this.contentTarget.hidden = true
  }

  destinationUrl(event) {
    const url = event.detail && event.detail.url
    if (!url) return null
    try {
      return new URL(url, window.location.href)
    } catch (_error) {
      return null
    }
  }

  showNetworkBanner() {
    if (this.hasNetworkBannerTarget) this.networkBannerTarget.hidden = false
  }

  hideNetworkBanner() {
    if (this.hasNetworkBannerTarget) this.networkBannerTarget.hidden = true
  }
}
