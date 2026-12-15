import { Controller } from "@hotwired/stimulus"

// Panier local persistant de la carte client (F04 options, F05 note, panier F06 partiel).
//
// Règles de RÉFÉRENCE dupliquées depuis Ruby (à garder synchronisées) :
//   - app/models/cart_line.rb : validation min/max par groupe, max(required ? 1 : 0, min_sel),
//     note ≤ 140 caractères, prix de ligne = (prix plat + somme deltas) × quantité ;
//   - app/models/cart.rb : total TTC = somme des lignes ;
//   - app/models/concerns/money_formatting.rb : « 8,50 € » (virgule, espace avant €).
// T-08 (F06) : l'envoi de la commande est un POST JSON vers /r/:slug/t/:token/orders ;
// le serveur recalcule intégralement prix et suppléments (ce JS ne sert qu'à l'affichage).
// Une Idempotency-Key (UUID) est générée par tentative de panier et régénérée à chaque
// modification du panier ; elle est conservée en cas d'échec pour qu'un réessai soit idempotent.
export default class extends Controller {
  static targets = ["drawer", "toggle", "count", "lines", "empty", "total", "submit"]

  connect() {
    this.lines = this.readCart()
    this.submitting = false
    this.availableIds = null
    this.pendingAvailability = false
    this.linesTarget.addEventListener("click", this.handleLineClick.bind(this))
    // F28 : réconciliation du panier local avec la liste des plats disponibles (polling).
    this.menuAvailabilityHandler = this.handleMenuAvailability.bind(this)
    this.element.addEventListener("bipcarte:menu-availability", this.menuAvailabilityHandler)
    this.render()
  }

  disconnect() {
    if (this.menuAvailabilityHandler) {
      this.element.removeEventListener("bipcarte:menu-availability", this.menuAvailabilityHandler)
    }
  }

  // Liste complète des plats disponibles reçue du polling : toute ligne du panier dont
  // le plat n'y figure pas (épuisé pendant la session ou avant le chargement de la
  // carte) est retirée et le client est prévenu. Le serveur refusera de toute façon la
  // commande (422). Pendant l'envoi, la purge est différée (panier figé).
  handleMenuAvailability(event) {
    const ids = event.detail && event.detail.availableIds
    if (!Array.isArray(ids)) return
    this.availableIds = new Set(ids.map(Number))
    this.reconcileAvailability()
  }

  reconcileAvailability() {
    if (!this.availableIds) return
    if (this.submitting) {
      this.pendingAvailability = true
      return
    }
    this.pendingAvailability = false

    const removed = this.lines.filter((line) => !this.availableIds.has(line.menuItemId))
    if (removed.length === 0) return

    this.lines = this.lines.filter((line) => this.availableIds.has(line.menuItemId))
    this.save()
    this.render()
    const names = removed.map((line) => `« ${line.name} »`).join(", ")
    const message = removed.length > 1
      ? `${names} ne sont plus disponibles et ont été retirés de votre panier.`
      : `${names} n'est plus disponible et a été retiré de votre panier.`
    this.showDrawerError(message)
  }

  // sessionStorage : clé scindée par slug de resto + token de table.
  get storageKey() {
    return `bipcarte:panier:v1:${this.data.get("slug")}:${this.data.get("token")}`
  }

  get idempotencyKeyStorageKey() {
    return `${this.storageKey}:idempotency-key`
  }

  get idempotencyKey() {
    let key = this.fallbackIdempotencyKey || null
    try {
      key = window.sessionStorage.getItem(this.idempotencyKeyStorageKey) || key
      if (!key) {
        key = this.newUuid()
        window.sessionStorage.setItem(this.idempotencyKeyStorageKey, key)
      }
    } catch (_error) {
      key = key || this.newUuid()
    }
    this.fallbackIdempotencyKey = key
    return key
  }

  rotateIdempotencyKey() {
    const key = this.newUuid()
    this.fallbackIdempotencyKey = key
    try {
      window.sessionStorage.setItem(this.idempotencyKeyStorageKey, key)
    } catch (_error) {
      // Stockage indisponible : la clé reste en mémoire.
    }
  }

  openSheet(event) {
    const itemId = event.currentTarget.dataset.itemId
    const sheet = this.element.querySelector(`#item-sheet-${itemId}`)
    if (!sheet) return
    this.syncSheet(sheet)
    this.sheetOpener = event.currentTarget
    // Focus rendu au bouton d'ouverture à la fermeture, quel que soit le moyen
    // (bouton Fermer, croix du sheet, Échap ou ajout au panier).
    sheet.addEventListener("close", () => {
      if (this.sheetOpener && this.sheetOpener.isConnected) this.sheetOpener.focus()
      this.sheetOpener = null
    }, { once: true })
    sheet.showModal()
  }

  closeSheet(event) {
    event.currentTarget.closest("dialog").close()
  }

  updateNoteCounter(event) {
    const textarea = event.currentTarget
    // Garde-fou en plus de maxlength="140" : la note ne dépasse jamais 140 caractères.
    if (textarea.value.length > 140) textarea.value = textarea.value.slice(0, 140)
    const counter = textarea.closest("dialog").querySelector("[data-cart-note-counter]")
    counter.textContent = `${textarea.value.length}/140`
  }

  // Limite max_sel des cases à cocher : on décoche l'excédent et on affiche le message clair.
  // Tient aussi à jour l'état visuel (option cochée) et le compteur de sélection du groupe.
  groupChanged(event) {
    const input = event.target
    if (!input.matches("input[type='checkbox'], input[type='radio']")) return

    const group = input.closest(".option-group")
    if (!group) return
    const sheet = input.closest("dialog")

    if (input.matches("input[type='checkbox']")) {
      const max = Number(group.dataset.max)
      const checked = group.querySelectorAll("input[type='checkbox']:checked")

      if (checked.length > max) {
        input.checked = false
        this.showSheetError(sheet, `« ${group.dataset.groupName} » : ${max} choix maximum`, group)
      } else {
        this.clearSheetError(sheet)
      }
    } else {
      this.clearSheetError(sheet)
    }

    this.syncGroup(group)
  }

  addToCart(event) {
    event.preventDefault()
    if (this.submitting) return
    const form = event.currentTarget
    const sheet = form.closest("dialog")
    const error = this.validateSheet(sheet)
    if (error) {
      this.showSheetError(sheet, error.message, error.group)
      return
    }

    const options = this.selectedOptions(sheet)
    const note = sheet.querySelector("[data-cart-note]").value.trim()
    const line = {
      lineId: this.newLineId(),
      menuItemId: Number(sheet.dataset.itemId),
      name: sheet.dataset.itemName,
      priceCents: Number(sheet.dataset.priceCents),
      options,
      note,
      qty: 1
    }

    const existing = this.lines.find((candidate) => this.sameLine(candidate, line))
    if (existing) {
      existing.qty += 1
    } else {
      this.lines.push(line)
    }

    this.save()
    this.resetSheet(form)
    sheet.close()
    this.render()
  }

  openDrawer() {
    // Réconciliation aussi à l'ouverture du panier (liste de disponibilité déjà connue).
    this.reconcileAvailability()
    this.render()
    if (!this.drawerTarget.open) this.drawerTarget.showModal()
  }

  closeDrawer() {
    this.drawerTarget.close()
  }

  // --- Validation (miroir de CartLine#option_groups_satisfied) ---

  validateSheet(sheet) {
    for (const group of sheet.querySelectorAll(".option-group")) {
      const min = Number(group.dataset.min)
      const max = Number(group.dataset.max)
      const required = group.dataset.required === "true"
      const minimum = required ? Math.max(min, 1) : min
      const count = group.querySelectorAll("input:checked").length

      if (count > max) return { message: `« ${group.dataset.groupName} » : ${max} choix maximum`, group }
      if (count < minimum) return { message: `« ${group.dataset.groupName} » : ${minimum} choix minimum`, group }
    }

    const note = sheet.querySelector("[data-cart-note]").value
    if (note.length > 140) return { message: `La note est trop longue (140 caractères maximum)`, group: null }
    return null
  }

  selectedOptions(sheet) {
    const options = []
    for (const group of sheet.querySelectorAll(".option-group")) {
      for (const input of group.querySelectorAll("input:checked")) {
        const label = input.closest("label")
        options.push({
          groupId: Number(group.dataset.groupId),
          groupName: group.dataset.groupName,
          optionId: Number(input.value),
          name: label.querySelector(".option-name").textContent,
          priceDeltaCents: Number(input.dataset.priceDeltaCents)
        })
      }
    }
    return options
  }

  sameLine(a, b) {
    const signature = (line) =>
      [line.menuItemId, line.note, line.options.map((o) => o.optionId).sort((x, y) => x - y).join(",")].join("|")
    return signature(a) === signature(b)
  }

  // --- Rendu du panier (DOM construit sans innerHTML : pas de XSS) ---

  render() {
    const count = this.lines.reduce((sum, line) => sum + line.qty, 0)
    this.countTarget.textContent = String(count)
    this.toggleTarget.setAttribute("aria-label", `Panier, ${count} article${count > 1 ? "s" : ""}`)

    this.linesTarget.replaceChildren()
    this.emptyTarget.hidden = this.lines.length > 0

    for (const line of this.lines) {
      this.linesTarget.appendChild(this.lineElement(line))
    }

    this.totalTarget.textContent = this.formatEuros(this.totalCents())
    if (this.hasSubmitTarget) {
      this.submitTarget.disabled = this.submitting || this.lines.length === 0
    }
  }

  // --- Envoi de la commande (F06) ---

  async submitOrder(event) {
    event.preventDefault()
    if (this.submitting) return

    if (this.lines.length === 0) {
      this.showDrawerError("Votre panier est vide.")
      return
    }

    const items = this.orderItems()
    const key = this.idempotencyKey
    this.submitting = true
    this.submitTarget.disabled = true
    this.submitTarget.setAttribute("aria-busy", "true")
    const initialLabel = this.submitTarget.textContent
    this.submitTarget.textContent = "Envoi en cours…"
    this.clearDrawerError()

    try {
      const response = await fetch(this.orderUrl(), {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
          "X-CSRF-Token": this.csrfToken(),
          "Idempotency-Key": key
        },
        body: JSON.stringify({ items: items })
      })

      const data = await response.json().catch(() => ({}))

      if (!response.ok) {
        this.showDrawerError(data.error || "La commande n'a pas pu être envoyée. Réessayez.")
        return
      }

      this.clearCart()
      window.location.assign(data.redirect_url)
    } catch (_error) {
      this.showDrawerError("La commande n'a pas pu être envoyée. Vérifiez votre connexion et réessayez.")
    } finally {
      this.submitting = false
      this.submitTarget.removeAttribute("aria-busy")
      this.submitTarget.textContent = initialLabel
      this.submitTarget.disabled = this.lines.length === 0
      // Purge différée pendant l'envoi : on la rejoue maintenant que le panier est libre.
      if (this.pendingAvailability) this.reconcileAvailability()
    }
  }

  orderUrl() {
    const slug = encodeURIComponent(this.data.get("slug"))
    const token = encodeURIComponent(this.data.get("token"))
    const orderId = this.data.get("orderId")
    if (orderId) return `/r/${slug}/t/${token}/o/${encodeURIComponent(orderId)}/rounds`
    return `/r/${slug}/t/${token}/orders`
  }

  // Le serveur ne reçoit que les identifiants/quantités/notes : aucun prix n'est envoyé
  // pour le calcul (il est relu en base côté serveur).
  orderItems() {
    return this.lines.map((line) => ({
      menu_item_id: line.menuItemId,
      qty: line.qty,
      note: line.note || "",
      option_ids: line.options.map((option) => option.optionId)
    }))
  }

  csrfToken() {
    const meta = document.querySelector("meta[name='csrf-token']")
    return meta ? meta.content : ""
  }

  clearCart() {
    this.lines = []
    this.fallbackIdempotencyKey = null
    try {
      window.sessionStorage.removeItem(this.storageKey)
      window.sessionStorage.removeItem(this.idempotencyKeyStorageKey)
    } catch (_error) {
      // Stockage indisponible : le panier en mémoire est déjà vidé.
    }
  }

  showDrawerError(message) {
    const error = this.drawerTarget.querySelector("[data-cart-error]")
    if (error) error.textContent = message
  }

  clearDrawerError() {
    const error = this.drawerTarget.querySelector("[data-cart-error]")
    if (error) error.textContent = ""
  }

  lineElement(line) {
    const item = document.createElement("li")
    item.className = "cart-line border-t border-border py-3"
    item.dataset.lineId = line.lineId

    const name = document.createElement("p")
    name.className = "cart-line-name m-0 font-bold text-ink"
    name.textContent = line.name
    item.appendChild(name)

    if (line.options.length > 0) {
      const options = document.createElement("p")
      options.className = "cart-line-options m-0 mt-0.5 text-sm text-ink-soft"
      options.textContent = line.options.map((option) => option.name).join(", ")
      item.appendChild(options)
    }

    if (line.note) {
      const note = document.createElement("p")
      note.className = "cart-line-note m-0 mt-0.5 text-sm text-ink-soft"
      note.textContent = `Note : ${line.note}`
      item.appendChild(note)
    }

    const controls = document.createElement("div")
    controls.className = "cart-line-controls mt-1.5 flex flex-wrap items-center gap-2"

    const decrement = this.controlButton("−", "Diminuer la quantité", "decrement", line.lineId)
    const qty = document.createElement("span")
    qty.className = "cart-line-qty bip-nums min-w-6 text-center font-bold"
    qty.textContent = String(line.qty)
    const increment = this.controlButton("+", "Augmenter la quantité", "increment", line.lineId)
    const remove = this.controlButton("Supprimer", `Supprimer ${line.name}`, "remove", line.lineId)

    controls.append(decrement, qty, increment, remove)
    item.appendChild(controls)

    const total = document.createElement("p")
    total.className = "cart-line-total bip-nums m-0 mt-1 font-bold text-ink"
    total.textContent = this.formatEuros(this.lineTotalCents(line))
    item.appendChild(total)

    return item
  }

  controlButton(label, ariaLabel, action, lineId) {
    const button = document.createElement("button")
    button.type = "button"
    button.className = "cart-line-button bip-focus inline-flex min-h-11 items-center justify-center rounded-md border border-border bg-surface px-3 font-semibold text-ink"
    button.textContent = label
    button.setAttribute("aria-label", ariaLabel)
    button.dataset.cartAction = action
    button.dataset.lineId = lineId
    return button
  }

  handleLineClick(event) {
    // Pendant l'envoi, le panier est figé : une modification en vol serait écrasée par
    // clearCart() au succès (et ferait tourner la clé d'idempotence en pleine requête).
    if (this.submitting) return
    const button = event.target.closest("[data-cart-action]")
    if (!button) return

    const line = this.lines.find((candidate) => candidate.lineId === button.dataset.lineId)
    if (!line) return

    switch (button.dataset.cartAction) {
      case "increment":
        line.qty += 1
        break
      case "decrement":
        line.qty -= 1
        if (line.qty <= 0) this.removeLine(line)
        break
      case "remove":
        this.removeLine(line)
        break
    }

    this.save()
    this.render()
  }

  removeLine(line) {
    this.lines = this.lines.filter((candidate) => candidate.lineId !== line.lineId)
  }

  // --- Calculs (miroir de CartLine / Cart) ---

  lineTotalCents(line) {
    const unit = line.priceCents + line.options.reduce((sum, option) => sum + option.priceDeltaCents, 0)
    return unit * line.qty
  }

  totalCents() {
    return this.lines.reduce((sum, line) => sum + this.lineTotalCents(line), 0)
  }

  formatEuros(cents) {
    const sign = cents < 0 ? "-" : ""
    const absolute = Math.abs(cents)
    const euros = Math.floor(absolute / 100)
    const centimes = String(absolute % 100).padStart(2, "0")
    return `${sign}${euros},${centimes} €`
  }

  // --- Persistance ---

  readCart() {
    try {
      const raw = window.sessionStorage.getItem(this.storageKey)
      const parsed = raw ? JSON.parse(raw) : []
      return Array.isArray(parsed) ? parsed : []
    } catch (_error) {
      return []
    }
  }

  save() {
    // Toute modification du panier = nouvelle tentative : nouvelle Idempotency-Key.
    this.rotateIdempotencyKey()
    try {
      window.sessionStorage.setItem(this.storageKey, JSON.stringify(this.lines))
    } catch (_error) {
      // Mode privé / stockage indisponible : le panier reste en mémoire pour la session.
    }
  }

  newUuid() {
    if (window.crypto && window.crypto.randomUUID) return window.crypto.randomUUID()
    return `idem-${Date.now()}-${Math.random().toString(36).slice(2)}`
  }

  resetSheet(form) {
    form.reset()
    for (const input of form.querySelectorAll("input[type='checkbox'], input[type='radio']")) input.checked = false
    const counter = form.querySelector("[data-cart-note-counter]")
    if (counter) counter.textContent = "0/140"
    const sheet = form.closest("dialog")
    this.clearSheetError(sheet)
    this.syncSheet(sheet)
  }

  newLineId() {
    return this.newUuid()
  }

  // --- États visuels et ARIA des options (aucun changement de la règle de validation) ---

  syncSheet(sheet) {
    for (const group of sheet.querySelectorAll(".option-group")) this.syncGroup(group)
  }

  syncGroup(group) {
    for (const label of group.querySelectorAll(".option")) {
      const input = label.querySelector("input")
      label.classList.toggle("option--checked", Boolean(input && input.checked))
    }
    const counter = group.querySelector("[data-group-count]")
    if (counter) {
      const checked = group.querySelectorAll("input:checked").length
      counter.textContent = `${checked}/${group.dataset.max}`
    }
  }

  showSheetError(sheet, message, group = null) {
    const error = sheet.querySelector("[data-cart-error]")
    if (error) error.textContent = message
    this.clearGroupErrors(sheet)
    if (group) this.markGroupError(sheet, group, error)
  }

  // Cible le groupe fautif : aria-invalid + aria-describedby vers le message, focus sur
  // la première option pour que le client puisse corriger immédiatement.
  markGroupError(sheet, group, error) {
    this.clearGroupErrors(sheet)
    group.classList.add("option-group--error")
    for (const input of group.querySelectorAll("input")) {
      input.setAttribute("aria-invalid", "true")
      if (error && error.id) input.setAttribute("aria-describedby", error.id)
    }
    const firstInput = group.querySelector("input")
    if (firstInput) firstInput.focus()
  }

  clearGroupErrors(sheet) {
    if (!sheet) return
    for (const group of sheet.querySelectorAll(".option-group")) {
      group.classList.remove("option-group--error")
      for (const input of group.querySelectorAll("input")) {
        input.removeAttribute("aria-invalid")
        input.removeAttribute("aria-describedby")
      }
    }
  }

  clearSheetError(sheet) {
    if (!sheet) return
    const error = sheet.querySelector("[data-cart-error]")
    if (error) error.textContent = ""
    this.clearGroupErrors(sheet)
  }
}
