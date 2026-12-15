import { Controller } from "@hotwired/stimulus"

// Alerte « commande prête » sur le suivi client (F19) :
// - la bannière est rendue par le serveur (au chargement ou remplacée par Turbo Stream) ;
// - l'audio et la vibration ne se déclenchent qu'après un premier geste utilisateur
//   (bouton « Activer les alertes » ou pointerdown/keydown/touchstart), conformément
//   à la politique autoplay ; le geste amorce réellement la lecture (play() muet puis
//   pause) pour débloquer l'élément <audio> sur iOS Safari ; si le navigateur refuse,
//   dégradation silencieuse ;
// - la bannière reste visible tant que l'utilisateur ne l'a pas masquée ;
// - l'état (alerté / masqué) est mémorisé par commande ET par tour en sessionStorage :
//   un nouveau tour (F07) sur la même commande rejoue la bannière et la sonnerie.
export default class extends Controller {
  static targets = [ "audio" ]
  static values = { orderId: String }

  connect() {
    this.unlocked = false
    this.pendingAlert = false
    this.focusedBanner = null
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
    } else {
      this.primeAudio()
    }
  }

  // Amorce la lecture dans le geste utilisateur : un play() muet accepté par le
  // navigateur débloque l'élément <audio> pour les play() ultérieurs hors geste.
  primeAudio() {
    if (!this.hasAudioTarget) return

    const audio = this.audioTarget
    try {
      audio.muted = true
      audio.currentTime = 0
      const playback = audio.play()
      const stop = () => {
        audio.pause()
        audio.currentTime = 0
        audio.muted = false
      }
      if (playback && typeof playback.then === "function") {
        playback.then(stop).catch(() => { audio.muted = false })
      } else {
        stop()
      }
    } catch (_error) {
      audio.muted = false
    }
  }

  checkReady() {
    const banner = this.element.querySelector("[data-ready-banner]")
    if (!banner) {
      this.pendingAlert = false
      this.focusedBanner = null
      return
    }

    if (this.storageGet("dismissed") === "true") {
      banner.hidden = true
      return
    }

    if (this.focusedBanner !== banner) {
      this.focusedBanner = banner
      const dismissButton = banner.querySelector(".ready-banner-dismiss")
      if (dismissButton) dismissButton.focus()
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
      this.audioTarget.muted = false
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
    this.storageSet("dismissed", "true")
  }

  currentRound() {
    const node = this.element.querySelector("[data-ready-alert-round]")
    return (node && node.dataset.readyAlertRound) || "1"
  }

  storageKey() {
    return `ready-alert:${this.orderIdValue || "order"}:${this.currentRound()}`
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
