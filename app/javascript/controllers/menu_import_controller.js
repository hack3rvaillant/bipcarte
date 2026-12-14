import { Controller } from "@hotwired/stimulus"

// Relecture du brouillon d'import de carte (F31) : ajoute une ligne de plat
// vierge à partir du <template> de la catégorie. Sans build, importmap only.
export default class extends Controller {
  static targets = ["template"]

  addRow(event) {
    const section = event.currentTarget.closest("[data-menu-import-category]")
    const template = section.querySelector("template[data-menu-import-target='template']")
    const rows = section.querySelector("[data-menu-import-target='rows']")
    if (!template || !rows) return

    const index = Date.now()
    const html = template.innerHTML.replaceAll("__INDEX__", String(index))
    rows.insertAdjacentHTML("beforeend", html)
  }
}
