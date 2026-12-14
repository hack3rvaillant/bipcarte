import { Controller } from "@hotwired/stimulus"

// Interrupteur « Épuisé » (F28) sur /admin/menu : réutilise le PATCH existant toggle_available
// sans rechargement de page. Sans JS, le bouton « Mettre à jour » soumet le formulaire ;
// avec JS, il est masqué au connect() pour éviter un second PATCH qui annulerait le premier.
export default class extends Controller {
  static targets = ["checkbox", "state", "fallback"]

  connect() {
    if (this.hasFallbackTarget) this.fallbackTarget.hidden = true
  }

  async toggle() {
    // Garde en vol : un double-tap ne doit pas envoyer deux PATCH non idempotents.
    if (this.busy) return
    this.busy = true

    const checked = this.checkboxTarget.checked
    const row = this.element.closest(".admin-row")
    // Construit le FormData avant de désactiver la case (les champs désactivés sont exclus).
    const body = new FormData(this.element)

    this.reflect(checked, row)
    this.checkboxTarget.disabled = true

    try {
      const response = await fetch(this.element.action, {
        method: "POST",
        body,
        headers: { "X-Requested-With": "XMLHttpRequest" }
      })
      // Session expirée : le serveur redirige vers /admin/login et fetch suit la redirection
      // (réponse 200 HTML) — ne jamais afficher « Enregistré ✓ » dans ce cas.
      if (!response.ok || new URL(response.url).pathname === "/admin/login") {
        throw new Error(`HTTP ${response.status}`)
      }
      this.showToast("Enregistré ✓")
    } catch (_error) {
      this.checkboxTarget.checked = !checked
      this.reflect(!checked, row)
      this.showToast("Enregistrement impossible. Réessayez.")
    } finally {
      this.checkboxTarget.disabled = false
      this.busy = false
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
