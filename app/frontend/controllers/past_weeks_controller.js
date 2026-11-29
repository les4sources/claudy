import { Controller } from "@hotwired/stimulus"

// Semaines passées repliées sur le mois en cours (Michael 2026-11-29), comme
// l'ancien agenda : la vue s'ouvre sur la semaine courante, un bouton déplie
// les précédentes sur place. Le repli est posé par le SERVEUR (classe
// `hidden`), pour que la page n'arrive pas dépliée puis ne saute.
// Le bouton ne navigue jamais (bug 2026-10-13 de l'ancien agenda : un lien
// vers une ancre rechargeait la page, qui re-masquait aussitôt les semaines).
export default class extends Controller {
  static targets = ["past", "toggler"]

  show(event) {
    event?.preventDefault()
    this.pastTargets.forEach((el) => el.classList.remove("hidden"))
    this.togglerTargets.forEach((el) => el.remove())
  }
}
