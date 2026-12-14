import { Controller } from "@hotwired/stimulus"

// Duplication d'un séjour (Michael, 2026-12-14) : le formulaire s'ouvre sans
// dates, donc sans rien de ce qui est daté (gîte nuit par nuit, espaces,
// camping, activités, dates des repas). Dès qu'une arrivée est saisie, on
// rappelle la page de duplication avec cette arrivée : le serveur recale toute
// la composition du séjour source dessus (`Stays::DuplicateService`).
// Posé sur le form NEW uniquement tant que la duplication n'a pas de dates.
export default class extends Controller {
  static values = { url: String }

  retime(event) {
    const arrival = event.target.value
    if (!arrival) return

    const url = new URL(this.urlValue, window.location.origin)
    url.searchParams.set("arrival_date", arrival)
    window.Turbo.visit(url.toString())
  }
}
