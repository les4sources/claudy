import { Controller } from "@hotwired/stimulus"

// Recharge la page après un délai, un nombre limité de fois (paramètre `n` de
// l'URL). Sert au retour de Stripe : le webhook qui confirme le paiement
// arrive souvent quelques secondes après le client.
export default class extends Controller {
  static values = { after: { type: Number, default: 4000 }, max: { type: Number, default: 15 } }

  connect() {
    const url = new URL(window.location.href)
    const count = parseInt(url.searchParams.get("n") || "0", 10)
    if (count >= this.maxValue) return

    url.searchParams.set("n", String(count + 1))
    this.timer = setTimeout(() => window.location.replace(url.toString()), this.afterValue)
  }

  disconnect() {
    clearTimeout(this.timer)
  }
}
