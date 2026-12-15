import { Controller } from "@hotwired/stimulus"

// Place le focus sur le résumé d'erreurs après un rendu 422 (COM-67) :
// les lecteurs d'écran annoncent les erreurs, puis les liens mènent aux champs.
export default class extends Controller {
  static targets = ["summary"]

  connect() {
    if (!this.hasSummaryTarget) return
    if (document.visibilityState !== "visible") return

    this.summaryTarget.focus()
  }
}
