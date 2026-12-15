import { Controller } from "@hotwired/stimulus"

// Alerte « commande prête » sur le suivi client (F19) :
// - la bannière est rendue par le serveur (au chargement ou remplacée par Turbo Stream) ;
// - l'audio et la vibration ne se déclenchent qu'après un premier geste utilisateur
//   (bouton « Activer les alertes » ou pointerdown/keydown/touchstart), conformément
//   à la politique autoplay ; si le navigateur refuse, dégradation silencieuse ;
// - la bannière reste visible tant que l'utilisateur ne l'a pas masquée ;
// - l'alerte n'est jouée qu'une fois par commande, même après un rechargement du
//   repli polling (mémorisé en sessionStorage).
export default class extends Controller {
  static targets = [ "audio" ]
  static values = { orderId: String }

  connect() {
    this.unlocked = false
    this.pendingAlert = false
    this.dismissed = this.storageGet("dismissed") === "true"
    this.gestureEvents = [ "pointerdown", "keydown", "touchstart" ]
    this.handleGesture = () => this.unlock()
    this.gestureEvents.forEach((eventName) => {
      document.addEventListener(eventName, this.handleGesture, { passive: true })
    })

    this.observer = new MutationObserver(() => this.checkReady())
    this.observer.observe(this.element, { childList: true, subtree: true })
    this.checkReady()
  }

  disconnect() {
    if (this.observer) this.observer.disconnect()
    this.gestureEvents.forEach((eventName) => {
      document.removeEventListener(eventName, this.handleGesture)
    })
  }

  unlock() {
    if (this.unlocked) return

    this.unlocked = true
    this.element.dataset.readyAlertUnlocked = "true"
    this.gestureEvents.forEach((eventName) => {
      document.removeEventListener(eventName, this.handleGesture)
    })

    if (this.pendingAlert) {
      this.pendingAlert = false
      this.ringAlert()
    }
  }

  checkReady() {
    const banner = this.element.querySelector("[data-ready-banner]")
    if (!banner) {
      this.pendingAlert = false
      return
    }

    if (this.dismissed) {
      banner.hidden = true
      return
    }

    if (this.storageGet("alerted") === "true") return

    if (!this.unlocked) {
      this.pendingAlert = true
      this.element.dataset.readyAlertPending = "true"
      return
    }

    this.ringAlert()
  }

  ringAlert() {
    this.storageSet("alerted", "true")
    this.element.dataset.readyAlertPending = "false"
    this.element.dataset.readyAlertRung = "true"
    this.playSound()
    this.vibrate()
  }

  playSound() {
    if (!this.hasAudioTarget) return

    try {
      this.audioTarget.currentTime = 0
      const playback = this.audioTarget.play()
      if (playback && typeof playback.catch === "function") playback.catch(() => {})
    } catch (_error) {
      // Audio refusé ou indisponible : la bannière reste visible, aucune erreur JS.
    }
  }

  vibrate() {
    try {
      if (typeof navigator.vibrate === "function") navigator.vibrate([ 200, 100, 200 ])
    } catch (_error) {
      // Vibration refusée ou indisponible : dégradation silencieuse.
    }
  }

  dismiss(event) {
    if (event) event.preventDefault()

    const banner = this.element.querySelector("[data-ready-banner]")
    if (banner) banner.hidden = true
    this.pendingAlert = false
    this.dismissed = true
    this.storageSet("dismissed", "true")
  }

  storageKey() {
    return `ready-alert:${this.orderIdValue || "order"}`
  }

  storageGet(name) {
    try {
      return window.sessionStorage.getItem(`${this.storageKey()}:${name}`)
    } catch (_error) {
      return null
    }
  }

  storageSet(name, value) {
    try {
      window.sessionStorage.setItem(`${this.storageKey()}:${name}`, value)
    } catch (_error) {
      // sessionStorage indisponible (navigation privée) : l'alerte reste fonctionnelle.
    }
  }
}
