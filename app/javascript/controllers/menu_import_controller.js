import { Controller } from "@hotwired/stimulus"

// Relecture du brouillon d'import de carte (F31) : ajoute une ligne de plat
// vierge à partir du <template> de la catégorie. Sans build, importmap only.
export default class extends Controller {
  static targets = ["template", "rows"]

  initialize() {
    this.rowSequence = 0
  }

  addRow(event) {
    const section = event.currentTarget.closest("[data-menu-import-category]")
    if (!section) return

    const template = this.templateTargets.find((target) => section.contains(target))
    const rows = this.rowsTargets.find((target) => section.contains(target))
    if (!template || !rows) return

    // Index non numérique unique par contrôleur : aucune collision en double-clic.
    this.rowSequence += 1
    const index = `new_${this.rowSequence}`
    const html = template.innerHTML.replaceAll("__INDEX__", index)
    rows.insertAdjacentHTML("beforeend", html)

    // Place le focus sur le premier champ de la ligne ajoutée (clavier/clavier virtuel).
    const addedRow = rows.lastElementChild
    addedRow?.querySelector("input:not([type=hidden]), select")?.focus()
  }
}
