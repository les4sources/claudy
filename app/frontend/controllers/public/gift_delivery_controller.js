import { Controller } from "@hotwired/stimulus"

// Envoi direct du bon à la personne (Michael, 2026-11-29) : la case ouvre
// l'email de la personne et la date d'envoi, qui deviennent obligatoires. Sans
// JavaScript, les champs restent visibles et le serveur ne lit que la case.
export default class extends Controller {
  static targets = ["toggle", "fields", "email", "date"]

  connect() {
    this.toggle()
  }

  toggle() {
    const open = this.toggleTarget.checked
    this.fieldsTarget.hidden = !open
    this.emailTarget.required = open
    this.dateTarget.required = open
    if (open && document.activeElement === this.toggleTarget) this.emailTarget.focus()
  }
}
