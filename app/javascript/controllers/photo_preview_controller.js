import { Controller } from "@hotwired/stimulus"

// Aperçu local de la photo choisie (aucun envoi réseau) avant enregistrement.
export default class extends Controller {
  static targets = ["input", "preview", "placeholder", "status"]

  connect() {
    this.element.dataset.photoPreviewConnected = "true"
  }

  preview() {
    const file = this.inputTarget.files && this.inputTarget.files[0]
    if (!file) return

    if (file.type.startsWith("image/")) {
      const reader = new FileReader()
      reader.addEventListener("load", () => this.showPreview(reader.result))
      reader.readAsDataURL(file)
    }

    if (this.hasStatusTarget) {
      this.statusTarget.textContent = `Photo sélectionnée : ${file.name} (enregistrez le plat pour la conserver).`
    }
  }

  showPreview(dataUrl) {
    let image = this.hasPreviewTarget ? this.previewTarget : null

    if (!image) {
      const frame = this.element.querySelector(".size-20")
      if (!frame) return
      image = document.createElement("img")
      image.dataset.photoPreviewTarget = "preview"
      image.alt = "Aperçu de la nouvelle photo"
      image.className = "size-full object-cover"
      frame.replaceChildren(image)
    }

    image.src = dataUrl

    if (this.hasPlaceholderTarget) this.placeholderTarget.remove()
  }
}
