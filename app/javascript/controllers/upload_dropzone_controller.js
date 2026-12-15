import { Controller } from "@hotwired/stimulus"

// Zone de dépôt de l'import de carte (F31) : nom du fichier choisi et aide
// immédiate (taille/format). Le serveur reste la seule source de validation ;
// sans JavaScript, le formulaire multipart fonctionne à l'identique.
const MAX_SIZE = 10 * 1024 * 1024
const ACCEPTED_TYPES = ["image/jpeg", "image/png", "application/pdf"]

export default class extends Controller {
  static targets = ["zone", "input", "name", "error"]

  connect() {
    this.update()
  }

  dragover(event) {
    event.preventDefault()
    this.zoneTarget.dataset.dragover = "true"
  }

  dragleave(event) {
    event.preventDefault()
    delete this.zoneTarget.dataset.dragover
  }

  drop(event) {
    event.preventDefault()
    delete this.zoneTarget.dataset.dragover

    const files = event.dataTransfer?.files
    if (files?.length) {
      this.inputTarget.files = files
      this.update()
    }
  }

  update() {
    const file = this.inputTarget.files[0]
    const problem = file ? this.problemFor(file) : null

    this.nameTarget.textContent = file ? `Fichier sélectionné : ${file.name} (${this.formatSize(file.size)})` : ""
    this.nameTarget.classList.toggle("hidden", !file)

    this.errorTarget.textContent = problem || ""
    this.errorTarget.classList.toggle("hidden", !problem)

    // Bloque la soumission navigateur sur un format/taille invalide ; le serveur
    // reste la seule source d'autorisation (validation complète côté Rails).
    this.inputTarget.setCustomValidity(problem || "")
  }

  problemFor(file) {
    if (file.size > MAX_SIZE) return "Ce fichier dépasse 10 Mo. Choisissez un fichier plus léger."
    if (file.type && !ACCEPTED_TYPES.includes(file.type)) {
      return "Format non pris en charge. Choisissez un JPEG, un PNG ou un PDF."
    }
    return null
  }

  formatSize(bytes) {
    if (bytes >= 1024 * 1024) return `${(bytes / (1024 * 1024)).toFixed(1).replace(".", ",")} Mo`
    return `${Math.max(1, Math.round(bytes / 1024))} Ko`
  }
}
