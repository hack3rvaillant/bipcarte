import { Controller } from "@hotwired/stimulus"

// Panier local persistant de la carte client (F04 options, F05 note, panier F06 partiel).
//
// Règles de RÉFÉRENCE dupliquées depuis Ruby (à garder synchronisées) :
//   - app/models/cart_line.rb : validation min/max par groupe, max(required ? 1 : 0, min_sel),
//     note ≤ 140 caractères, prix de ligne = (prix plat + somme deltas) × quantité ;
//   - app/models/cart.rb : total TTC = somme des lignes ;
//   - app/models/concerns/money_formatting.rb : « 8,50 € » (virgule, espace avant €).
// T-08 recalculera le total côté serveur avec les classes Ruby : ce JS ne sert qu'à l'affichage.
export default class extends Controller {
  static targets = ["drawer", "toggle", "count", "lines", "empty", "total", "barTotal"]

  connect() {
    this.lines = this.readCart()
    this.linesTarget.addEventListener("click", this.handleLineClick.bind(this))
    for (const sheet of this.element.querySelectorAll("[data-cart-sheet]")) this.refreshSheet(sheet)
    this.render()
  }

  // sessionStorage : clé scindée par slug de resto + token de table.
  get storageKey() {
    return `bipcarte:panier:v1:${this.data.get("slug")}:${this.data.get("token")}`
  }

  openSheet(event) {
    const itemId = event.currentTarget.dataset.itemId
    const sheet = this.element.querySelector(`#item-sheet-${itemId}`)
    if (!sheet) return
    this.refreshSheet(sheet)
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
    this.refreshSheet(textarea.closest("dialog"))
  }

  // Surbrillance des options cochées (.bip-opt--checked), état erreur des groupes obligatoires
  // (.bip-error-text sous le groupe + bouton désactivé) et limite max_sel des cases à cocher.
  groupChanged(event) {
    const input = event.target
    if (!input.matches("input[type='checkbox'], input[type='radio']")) return

    const sheet = input.closest("dialog")
    const group = input.closest(".bip-optgroup")
    let message = null

    if (input.matches("input[type='checkbox']")) {
      const max = Number(group.dataset.max)
      if (group.querySelectorAll("input[type='checkbox']:checked").length > max) {
        input.checked = false
        message = `« ${group.dataset.groupName} » : ${max} choix maximum`
      }
    }

    this.refreshSheet(sheet)
    if (message) this.showSheetError(sheet, message)
  }

  addToCart(event) {
    event.preventDefault()
    const form = event.currentTarget
    const sheet = form.closest("dialog")
    const error = this.validateSheet(sheet)
    if (error) {
      this.showSheetError(sheet, error)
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
    this.render()
    if (!this.drawerTarget.open) this.drawerTarget.showModal()
  }

  closeDrawer() {
    this.drawerTarget.close()
  }

  // --- États visuels de la feuille d'options ---

  refreshSheet(sheet) {
    for (const group of sheet.querySelectorAll(".bip-optgroup")) {
      for (const label of group.querySelectorAll(".bip-opt")) {
        const input = label.querySelector("input")
        label.classList.toggle("bip-opt--checked", Boolean(input && input.checked))
      }

      const message = this.groupError(group)
      group.classList.toggle("bip-optgroup--invalid", Boolean(message))
      const groupError = group.querySelector("[data-group-error]")
      if (groupError) {
        groupError.textContent = message || ""
        groupError.hidden = !message
      }
    }

    const firstError = this.firstGroupError(sheet)
    this.showSheetError(sheet, firstError || "")

    const submit = sheet.querySelector("[data-cart-submit]")
    if (submit) {
      submit.disabled = Boolean(firstError)
      submit.setAttribute("aria-disabled", String(Boolean(firstError)))
    }
  }

  groupError(group) {
    const min = Number(group.dataset.min)
    const max = Number(group.dataset.max)
    const required = group.dataset.required === "true"
    const minimum = required ? Math.max(min, 1) : min
    const count = group.querySelectorAll("input:checked").length

    if (count > max) return `« ${group.dataset.groupName} » : ${max} choix maximum`
    if (count < minimum) return `« ${group.dataset.groupName} » : ${minimum} choix minimum`
    return null
  }

  firstGroupError(sheet) {
    for (const group of sheet.querySelectorAll(".bip-optgroup")) {
      const message = this.groupError(group)
      if (message) return message
    }
    return null
  }

  // --- Validation (miroir de CartLine#option_groups_satisfied) ---

  validateSheet(sheet) {
    const groupError = this.firstGroupError(sheet)
    if (groupError) return groupError

    const note = sheet.querySelector("[data-cart-note]").value
    if (note.length > 140) return `La note est trop longue (140 caractères maximum)`
    return null
  }

  selectedOptions(sheet) {
    const options = []
    for (const group of sheet.querySelectorAll(".bip-optgroup")) {
      for (const input of group.querySelectorAll("input:checked")) {
        const label = input.closest("label")
        options.push({
          groupId: Number(group.dataset.groupId),
          groupName: group.dataset.groupName,
          optionId: Number(input.value),
          name: label.querySelector(".bip-opt-name").textContent,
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

    const total = this.formatEuros(this.totalCents())
    this.totalTarget.textContent = total
    if (this.hasBarTotalTarget) this.barTotalTarget.textContent = total
  }

  lineElement(line) {
    const item = document.createElement("li")
    item.className = "bip-cartline"
    item.dataset.lineId = line.lineId

    const body = document.createElement("div")
    body.className = "bip-cartline-body"
    item.appendChild(body)

    const name = document.createElement("p")
    name.className = "bip-cartline-name"
    name.textContent = line.name
    body.appendChild(name)

    if (line.options.length > 0) {
      const options = document.createElement("p")
      options.className = "bip-cartline-opts"
      options.textContent = line.options.map((option) => option.name).join(", ")
      body.appendChild(options)
    }

    if (line.note) {
      const note = document.createElement("p")
      note.className = "bip-cartline-note"
      note.textContent = `Note : ${line.note}`
      body.appendChild(note)
    }

    const controls = document.createElement("div")
    controls.className = "bip-qty"

    const decrement = this.controlButton("−", "Diminuer la quantité", "decrement", line.lineId)
    const qty = document.createElement("span")
    qty.className = "bip-qty-val"
    qty.textContent = String(line.qty)
    const increment = this.controlButton("+", "Augmenter la quantité", "increment", line.lineId)
    const remove = this.controlButton("✕", `Supprimer ${line.name}`, "remove", line.lineId)
    remove.classList.add("bip-qty-remove")

    controls.append(decrement, qty, increment, remove)
    body.appendChild(controls)

    const price = document.createElement("span")
    price.className = "bip-cartline-price"
    price.textContent = this.formatEuros(this.lineTotalCents(line))
    item.appendChild(price)

    return item
  }

  controlButton(label, ariaLabel, action, lineId) {
    const button = document.createElement("button")
    button.type = "button"
    button.className = "bip-qty-btn"
    button.textContent = label
    button.setAttribute("aria-label", ariaLabel)
    button.dataset.cartAction = action
    button.dataset.lineId = lineId
    return button
  }

  handleLineClick(event) {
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
    try {
      window.sessionStorage.setItem(this.storageKey, JSON.stringify(this.lines))
    } catch (_error) {
      // Mode privé / stockage indisponible : le panier reste en mémoire pour la session.
    }
  }

  resetSheet(form) {
    form.reset()
    for (const input of form.querySelectorAll("input[type='checkbox'], input[type='radio']")) input.checked = false
    const counter = form.querySelector("[data-cart-note-counter]")
    if (counter) counter.textContent = "0/140"
    this.refreshSheet(form.closest("dialog"))
  }

  newLineId() {
    if (window.crypto && window.crypto.randomUUID) return window.crypto.randomUUID()
    return `ligne-${Date.now()}-${Math.random().toString(36).slice(2)}`
  }

  showSheetError(sheet, message) {
    const error = sheet.querySelector("[data-cart-error]")
    if (!error) return
    error.textContent = message
    error.hidden = !message
  }

  clearSheetError(sheet) {
    this.showSheetError(sheet, "")
  }
}
