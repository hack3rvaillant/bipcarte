import { Controller } from "@hotwired/stimulus"

// Alerte « commande prête » (F19, UI COM-53) : la bannière est rendue côté
// serveur quand le statut passe à `ready`. Ce contrôleur joue un bip court
// (Web Audio, aucun fichier audio) et déclenche une vibration uniquement après
// un premier geste utilisateur (politique autoplay), et retient le rejet
// « J'ai compris » pour la session.
const STORAGE_PREFIX = "bipcarte:ready-dismissed:"

export default class extends Controller {
  static values = { orderId: Number }

  connect() {
    if (this.dismissed) {
      this.element.hidden = true
      return
    }

    this.handleGesture = () => {
      this.unbindGesture()
      this.notify()
    }
    this.bindGesture()

    if (navigator.userActivation && navigator.userActivation.hasBeenActive) {
      this.notify()
    }
  }

  disconnect() {
    this.unbindGesture()
  }

  dismiss() {
    this.element.hidden = true
    try {
      window.sessionStorage.setItem(this.storageKey, "1")
    } catch (_error) {
      // Stockage indisponible (navigation privée stricte) : la bannière reste masquée pour cette page.
    }
  }

  notify() {
    this.playChime()
    this.vibrate()
  }

  vibrate() {
    // Mouvement : on respecte prefers-reduced-motion comme pour les animations CSS.
    if (window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches) return

    try {
      if (navigator.vibrate) navigator.vibrate([200, 100, 200])
    } catch (_error) {
      // Vibration refusée par le navigateur : le son et la bannière suffisent.
    }
  }

  playChime() {
    const AudioContextClass = window.AudioContext || window.webkitAudioContext
    if (!AudioContextClass) return

    try {
      const context = new AudioContextClass()
      const now = context.currentTime
      ;[880, 1320].forEach((frequency, index) => {
        const oscillator = context.createOscillator()
        const gain = context.createGain()
        const start = now + index * 0.22
        oscillator.type = "sine"
        oscillator.frequency.value = frequency
        gain.gain.setValueAtTime(0.0001, start)
        gain.gain.exponentialRampToValueAtTime(0.2, start + 0.02)
        gain.gain.exponentialRampToValueAtTime(0.0001, start + 0.18)
        oscillator.connect(gain).connect(context.destination)
        oscillator.start(start)
        oscillator.stop(start + 0.2)
      })
      window.setTimeout(() => context.close(), 700)
    } catch (_error) {
      // Audio indisponible : on n'empêche ni la bannière ni la vibration.
    }
  }

  get gestureEvents() {
    return ["pointerdown", "keydown", "touchstart"]
  }

  get storageKey() {
    return `${STORAGE_PREFIX}${this.orderIdValue}`
  }

  get dismissed() {
    try {
      return window.sessionStorage.getItem(this.storageKey) === "1"
    } catch (_error) {
      return false
    }
  }

  bindGesture() {
    this.gestureEvents.forEach((name) => {
      window.addEventListener(name, this.handleGesture, { once: true, passive: true })
    })
  }

  unbindGesture() {
    if (!this.handleGesture) return
    this.gestureEvents.forEach((name) => window.removeEventListener(name, this.handleGesture))
  }
}
