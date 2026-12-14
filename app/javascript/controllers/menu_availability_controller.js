import { Controller } from "@hotwired/stimulus"

// F28 — retrait à chaud des plats épuisés (≤ 5 s), sans rechargement.
//
// Interroge l'endpoint de disponibilité toutes les 3 s (intervalle < 5 s, valeur
// configurable via data-menu-availability-interval-value) : les plats absents de la
// réponse sont retirés du DOM, le panier local est purgé (événement
// `bipcarte:menu-items-unavailable` capté par cart_controller) et un message est
// annoncé (role="status"). Un plat remis en vente déclenche un rechargement de la carte
// (le panier survit en sessionStorage).
export default class extends Controller {
  static targets = [ "notice" ]
  static values = { url: String, interval: { type: Number, default: 3000 } }

  connect() {
    this.knownIds = new Set(this.domItemIds())
    this.refreshing = false
    this.timer = window.setInterval(() => this.refresh(), this.intervalValue)
  }

  disconnect() {
    window.clearInterval(this.timer)
  }

  domItems() {
    return Array.from(this.element.querySelectorAll("[data-menu-item-id]"))
  }

  domItemIds() {
    return this.domItems().map((element) => Number(element.dataset.menuItemId))
  }

  async refresh() {
    if (this.refreshing || document.hidden) return
    this.refreshing = true

    try {
      const response = await fetch(this.urlValue, {
        headers: { Accept: "application/json" },
        cache: "no-store"
      })
      if (!response.ok) return

      const data = await response.json()
      const ids = Array.isArray(data.menu_item_ids) ? data.menu_item_ids.map(Number) : null
      this.apply(ids)
    } catch (_error) {
      // Réseau momentanément indisponible : on retentera au prochain tick.
    } finally {
      this.refreshing = false
    }
  }

  apply(availableIds) {
    if (!availableIds) return
    const available = new Set(availableIds)
    const removedIds = []
    const removedNames = []

    for (const element of this.domItems()) {
      const id = Number(element.dataset.menuItemId)
      if (available.has(id)) continue

      const name = element.querySelector(".item-name")?.textContent?.trim() || "Un plat"
      removedIds.push(id)
      removedNames.push(name)
      element.remove()
    }

    if (removedIds.length > 0) {
      this.showNotice(removedNames)
      this.element.dispatchEvent(new CustomEvent("bipcarte:menu-items-unavailable", {
        bubbles: true,
        detail: { ids: removedIds }
      }))
    }

    const newlyAvailable = availableIds.some((id) => !this.knownIds.has(id))
    if (newlyAvailable) {
      window.location.reload()
      return
    }

    this.knownIds = available
  }

  showNotice(names) {
    if (!this.hasNoticeTarget) return
    const quoted = names.map((name) => `« ${name} »`).join(", ")
    const verb = names.length > 1 ? "ne sont plus disponibles" : "n'est plus disponible"
    this.noticeTarget.textContent = `${quoted} ${verb}.`
    this.noticeTarget.hidden = false
  }
}
