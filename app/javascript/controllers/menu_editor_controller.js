import { Controller } from "@hotwired/stimulus"

// Interrupteur « Épuisé » (F28) sur /admin/menu : réutilise le PATCH existant toggle_available
// sans rechargement de page. Sans JS, le bouton « Mettre à jour » (sr-only) soumet le formulaire.
export default class extends Controller {
  static targets = ["checkbox", "state"]

  async toggle() {
    const checked = this.checkboxTarget.checked
    const row = this.element.closest(".admin-row")

    this.reflect(checked, row)

    try {
      const response = await fetch(this.element.action, {
        method: "POST",
        body: new FormData(this.element),
        headers: { "X-Requested-With": "XMLHttpRequest" }
      })
      if (!response.ok) throw new Error(`HTTP ${response.status}`)
      this.showToast("Enregistré ✓")
    } catch (_error) {
      this.checkboxTarget.checked = !checked
      this.reflect(!checked, row)
      this.showToast("Enregistrement impossible. Réessayez.")
    }
  }

  reflect(checked, row) {
    if (row) row.classList.toggle("admin-row--out", checked)
    if (this.hasStateTarget) this.stateTarget.textContent = checked ? "Épuisé" : "Disponible"
    if (!row) return

    const title = row.querySelector(".row-title")
    const badge = row.querySelector(".bip-out-badge")
    if (checked && !badge && title) {
      const span = document.createElement("span")
      span.className = "bip-out-badge"
      span.textContent = "Épuisé"
      title.append(" ", span)
    } else if (!checked && badge) {
      badge.remove()
    }
  }

  showToast(message) {
    const toast = document.querySelector("[data-menu-editor-toast]")
    if (!toast) return
    toast.textContent = message
    toast.hidden = false
    clearTimeout(this.toastTimer)
    this.toastTimer = setTimeout(() => { toast.hidden = true }, 2500)
  }

  disconnect() {
    clearTimeout(this.toastTimer)
  }
}
