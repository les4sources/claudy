import { Controller } from "@hotwired/stimulus"

// Barre latérale de la nouvelle interface : toujours en icônes seules (Michael
// 2026-12-22), avec une infobulle au survol ou au focus de chaque entrée.
//
// L'infobulle est en `position: fixed`, posée ici à hauteur de l'entrée :
// la barre défile (`overflow-y: auto`) et couperait une bulle en CSS pur.
export default class extends Controller {
  static targets = ["tip"]

  showTip(event) {
    const item = event.target.closest("[data-tip]")
    if (!item || !this.element.contains(item)) return
    // Menu du compte ouvert : la bulle du nom se poserait sur « Me déconnecter ».
    if (item.closest("details[open]")) return
    const rect = item.getBoundingClientRect()
    this.tipTarget.textContent = item.dataset.tip
    this.tipTarget.hidden = false
    this.tipTarget.style.top = `${rect.top + rect.height / 2}px`
    this.tipTarget.style.left = `${rect.right + 12}px`
  }

  hideTip(event) {
    // Passer d'une entrée à son icône ne doit pas faire clignoter la bulle.
    if (event?.relatedTarget && event.target.closest("[data-tip]")?.contains(event.relatedTarget)) return
    this.tipTarget.hidden = true
  }
}
