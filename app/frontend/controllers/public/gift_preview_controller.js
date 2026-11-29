import { Controller } from "@hotwired/stimulus"

// Aperçu vivant du bon cadeau (Michael, 2026-11-29). La petite carte, au
// dessin du vrai bon, se remplit pendant qu'on tape : le montant, « Pour Léa »,
// le petit mot. Quand tout ce qu'il faut pour payer est rempli, un ruban doré
// vient la nouer (classe `is-tied`, gift_preview.css).
//
// Posé sur le parent commun du formulaire et de l'aperçu : les événements
// `input` et `change` des champs remontent jusqu'ici.
export default class extends Controller {
  static targets = ["card", "amount", "recipientLine", "recipient", "message", "status"]
  static values = { min: Number, max: Number }

  connect() {
    this.update()
  }

  update() {
    const euros = this.amountEuros()
    const amountOk = Number.isFinite(euros) && euros >= this.minValue && euros <= this.maxValue
    this.amountTarget.textContent = amountOk ? this.format(euros) : "… €"

    const recipient = this.value("gift_voucher[recipient_name]")
    this.recipientTarget.textContent = recipient
    this.recipientLineTarget.hidden = recipient === ""

    const message = this.value("gift_voucher[message]")
    this.messageTarget.textContent = message
    this.messageTarget.hidden = message === ""

    const tied = amountOk && this.filled("gift_voucher[buyer_name]") && this.filled("gift_voucher[buyer_email]") &&
      this.deliveryReady()
    this.cardTarget.classList.toggle("is-tied", tied)
    this.statusTarget.textContent = tied
      ? "Ton bon est prêt à être offert."
      : "Remplis ton nom et ton email : on y noue le ruban."
  }

  amountEuros() {
    const choice = this.element.querySelector('input[name="gift_voucher[amount_choice]"]:checked')
    if (!choice) return NaN
    const raw = choice.value === "other" ? this.value("gift_voucher[custom_amount]") : choice.value
    return parseFloat(raw.replace(",", "."))
  }

  // L'envoi direct à la personne, s'il est demandé, veut son email et sa date.
  deliveryReady() {
    const toggle = this.element.querySelector('input[type="checkbox"][name="gift_voucher[send_to_recipient]"]')
    if (!toggle?.checked) return true
    return this.filled("gift_voucher[recipient_email]") && this.filled("gift_voucher[send_on]")
  }

  field(name) {
    return this.element.querySelector(`[name="${name}"]:not([type="hidden"])`)
  }

  value(name) {
    return (this.field(name)?.value || "").trim()
  }

  // Rempli ET valable aux yeux du navigateur (une adresse email bien formée).
  filled(name) {
    const input = this.field(name)
    return !!input && input.value.trim() !== "" && input.checkValidity()
  }

  format(euros) {
    const whole = Number.isInteger(euros)
    return new Intl.NumberFormat("fr-BE", {
      style: "currency", currency: "EUR",
      minimumFractionDigits: whole ? 0 : 2, maximumFractionDigits: whole ? 0 : 2
    }).format(euros)
  }
}
