import { Controller } from "@hotwired/stimulus"

// Repère de catégorie active dans la carte client : le lien collant dont la section
// est en cours de lecture porte aria-current="true". Purement visuel/ARIA, aucun
// impact sur la navigation par ancres.
export default class extends Controller {
  static targets = ["link"]

  connect() {
    this.sections = this.linkTargets
      .map((link) => document.getElementById(link.hash.slice(1)))
      .filter(Boolean)
    this.update = this.update.bind(this)
    window.addEventListener("scroll", this.update, { passive: true })
    window.addEventListener("hashchange", this.update)
    this.update()
  }

  disconnect() {
    window.removeEventListener("scroll", this.update)
    window.removeEventListener("hashchange", this.update)
  }

  update() {
    if (this.sections.length === 0) return

    const nav = this.element.querySelector(".menu-categories")
    // La barre de catégories est dans l'en-tête collant : on cale le seuil sur son
    // bas (hauteur réelle de l'en-tête collant), pas seulement sur la nav.
    const offset = nav ? nav.getBoundingClientRect().bottom + 8 : 16
    let currentId = this.sections[0].id

    for (const section of this.sections) {
      if (section.getBoundingClientRect().top - offset <= 0) currentId = section.id
    }

    for (const link of this.linkTargets) {
      if (link.hash.slice(1) === currentId) {
        link.setAttribute("aria-current", "true")
      } else {
        link.removeAttribute("aria-current")
      }
    }
  }
}
