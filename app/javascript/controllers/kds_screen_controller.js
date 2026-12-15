import { Controller } from "@hotwired/stimulus"

// Confort de l'écran cuisine (COM-54) : bandeau de reconnexion, horloge et
// temps écoulé, flash 2 s sur les nouvelles cartes, conservation du défilement
// lors du rechargement de repli. Ne touche ni à la sonnerie ni au polling
// (kitchen_controller.js reste seul responsable des transitions et du repli).
export default class extends Controller {
  static targets = ["banner", "clock", "board"]
  static values = { restaurantId: Number }

  connect() {
    this.seenIds = new Set(this.orderIds())
    this.scrollKey = `bipcarte:kitchen:scroll:${this.restaurantIdValue || "default"}`
    this.restoreScroll()

    this.handleScroll = () => {
      try {
        window.sessionStorage.setItem(this.scrollKey, String(Math.round(window.scrollY)))
      } catch (error) {}
    }
    window.addEventListener("scroll", this.handleScroll, { passive: true })

    this.handleNetwork = () => this.updateConnection()
    window.addEventListener("online", this.handleNetwork)
    window.addEventListener("offline", this.handleNetwork)

    this.observer = new MutationObserver(() => {
      this.updateConnection()
      this.boardChanged()
    })
    this.observer.observe(this.element, {
      childList: true,
      subtree: true,
      attributes: true,
      attributeFilter: ["connected"]
    })

    this.clockTimer = setInterval(() => this.tick(), 30000)
    this.tick()
    this.updateConnection()
  }

  disconnect() {
    if (this.observer) this.observer.disconnect()
    clearInterval(this.clockTimer)
    window.removeEventListener("scroll", this.handleScroll)
    window.removeEventListener("online", this.handleNetwork)
    window.removeEventListener("offline", this.handleNetwork)
  }

  orderIds() {
    if (!this.hasBoardTarget) return []

    return Array.from(this.boardTarget.querySelectorAll("[data-kitchen-order-id]"))
      .map((node) => node.dataset.kitchenOrderId)
  }

  boardChanged() {
    const ids = this.orderIds()
    const newIds = ids.filter((id) => !this.seenIds.has(id))
    this.seenIds = new Set(ids)

    newIds.forEach((id) => this.flashCard(id))
  }

  flashCard(id) {
    const card = this.boardTarget.querySelector(`[data-kitchen-order-id="${id}"]`)
    if (!card) return

    card.classList.add("kitchen-card--fresh")
    setTimeout(() => card.classList.remove("kitchen-card--fresh"), 2000)
  }

  updateConnection() {
    if (!this.hasBannerTarget) return

    const offline = navigator.onLine === false
    const source = this.element.querySelector("turbo-cable-stream-source")
    const cableDown = !source || !source.hasAttribute("connected")
    this.bannerTarget.hidden = !(offline || cableDown)
  }

  restoreScroll() {
    try {
      const saved = Number(window.sessionStorage.getItem(this.scrollKey))
      if (saved > 0) requestAnimationFrame(() => window.scrollTo(0, saved))
    } catch (error) {}
  }

  tick() {
    const now = new Date()

    if (this.hasClockTarget) {
      this.clockTarget.textContent = this.formatTime(now)
      this.clockTarget.setAttribute("datetime", now.toISOString())
    }

    this.element.querySelectorAll("[data-kds-age]").forEach((node) => {
      const createdAt = new Date(node.dataset.createdAt)
      if (!Number.isNaN(createdAt.getTime())) node.textContent = this.ageLabel(createdAt, now)
    })
  }

  formatTime(date) {
    return date.toLocaleTimeString("fr-FR", { hour: "2-digit", minute: "2-digit" })
  }

  ageLabel(createdAt, now) {
    const minutes = Math.floor((now - createdAt) / 60000)
    if (minutes < 1) return "à l'instant"
    if (minutes < 60) return `il y a ${minutes} min`

    return `il y a ${Math.floor(minutes / 60)} h`
  }
}
