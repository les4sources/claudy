import { Controller } from "@hotwired/stimulus"

// Montant d'un bon cadeau (Michael, 2026-11-29) : quatre montants proposés, ou
// « Autre montant ». Le champ libre ne s'ouvre que pour « Autre montant », et
// devient alors obligatoire. Sans JavaScript, le champ reste visible et le
// serveur fait tout le contrôle.
export default class extends Controller {
  static targets = ["choice", "custom", "input"]

  connect() {
    this.toggle()
  }

  toggle() {
    const other = this.choiceTargets.find((radio) => radio.value === "other")
    const open = !!other?.checked
    this.customTarget.hidden = !open
    this.inputTarget.required = open
    if (open && document.activeElement === other) this.inputTarget.focus()
  }
}
