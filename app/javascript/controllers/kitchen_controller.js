import { Controller } from "@hotwired/stimulus"

// Écran cuisine (F22) :
// - sonnerie sur nouvelle commande, uniquement après un premier geste utilisateur
//   (politique autoplay : déverrouillage au premier pointerdown/keydown/touchstart) ;
// - repli polling : si le WebSocket Turbo Streams n'est pas connecté, l'écran se
//   recharge tout seul toutes les ~3 s (intervalle configurable via data-kitchen-poll-interval-value).
export default class extends Controller {
  static targets = ["audio", "board"]
  static values = { pollInterval: Number }

  connect() {
    this.unlocked = false
    this.pendingBell = false
    this.knownOrderIds = new Set(this.orderIds())
    this.gestureEvents = ["pointerdown", "keydown", "touchstart"]
    this.handleGesture = () => this.unlock()
    this.gestureEvents.forEach((eventName) => {
      document.addEventListener(eventName, this.handleGesture, { passive: true })
    })

    this.observer = new MutationObserver(() => this.boardChanged())
    this.observer.observe(this.boardTarget, { childList: true, subtree: true })
    this.pollTimer = setInterval(() => this.checkConnection(), this.pollIntervalValue || 3000)
  }

  disconnect() {
    if (this.observer) this.observer.disconnect()
    clearInterval(this.pollTimer)
    this.gestureEvents.forEach((eventName) => {
      document.removeEventListener(eventName, this.handleGesture)
    })
  }

  unlock() {
    if (this.unlocked) return

    this.unlocked = true
    this.element.dataset.kitchenUnlocked = "true"
    this.gestureEvents.forEach((eventName) => {
      document.removeEventListener(eventName, this.handleGesture)
    })

    if (this.pendingBell) {
      this.pendingBell = false
      this.ringBell()
    }
  }

  orderIds() {
    return Array.from(this.boardTarget.querySelectorAll("[data-kitchen-order-id]"))
      .map((node) => node.dataset.kitchenOrderId)
  }

  boardChanged() {
    const ids = this.orderIds()
    const newIds = ids.filter((id) => !this.knownOrderIds.has(id))
    this.knownOrderIds = new Set(ids)

    if (newIds.length > 0) this.ringBell()
  }

  ringBell() {
    if (!this.unlocked) {
      this.pendingBell = true
      this.element.dataset.kitchenBellPending = "true"
      return
    }

    this.element.dataset.kitchenBellPending = "false"
    this.element.dataset.kitchenBellRung = "true"
    if (!this.hasAudioTarget) return

    this.audioTarget.currentTime = 0
    const playback = this.audioTarget.play()
    if (playback && typeof playback.catch === "function") playback.catch(() => {})
  }

  checkConnection() {
    if (document.visibilityState === "hidden") return

    const source = this.element.querySelector("turbo-cable-stream-source")
    if (source && source.hasAttribute("connected")) return

    window.location.reload()
  }
}
