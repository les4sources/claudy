import { Controller } from "@hotwired/stimulus"

// Formulaire CRUD Séjour admin (epic #66, Phase 1). Bascule client existant /
// nouveau client : seul le panneau actif est visible (les deux restent dans le
// DOM, le contrôleur ne soumet pas côté client — c'est `customer_mode` qui dit
// au serveur quel panneau lire).
//
// Usage (dans stays/_form) :
//   form(data-controller="stay-form")
//     input[type=radio name="stay[customer_mode]"] (data-action="change->stay-form#toggleCustomer")
//     div(data-stay-form-target="existingPanel")
//     div(data-stay-form-target="newPanel")
//     select[name="stay[platform]"] (data-stay-form-target="platform" data-action="change->stay-form#syncChannelFromPlatform")
//     select[name="stay[source]"]   (data-stay-form-target="source")
export default class extends Controller {
  static targets = [
    "existingPanel",
    "newPanel",
    "platform",
    "source",
    "roomsPanel",
    "roomsGroup",
    "lodgingGrid",
    "lodgingSelectPanel",
    "lodgingSelect",
    "lodgingGridHint",
    "orgToggle",
    "orgName",
  ]

  connect() {
    this.toggleCustomer()
    this.toggleBookingMode()
  }

  // La grille hébergement vit dans le frame `stay_compose_grids` : elle est
  // remplacée à chaque changement de dates. Quand elle (ré)apparaît, on ré-applique
  // l'état du mode d'occupation (afficher/masquer, activer/désactiver ses champs).
  lodgingGridTargetConnected() {
    this.toggleBookingMode()
  }

  // Mode d'occupation (epic #81, Phase 5) : gîte entier / chambres seules. En mode
  // chambres, on révèle le panneau des chambres (et le bon groupe de gîte) ; sinon
  // on le masque. Idempotent — rappelé au connect pour restaurer l'état à l'édition.
  toggleBookingMode() {
    const rooms = this.bookingMode() === "rooms"
    if (this.hasRoomsPanelTarget) this.roomsPanelTarget.classList.toggle("hidden", !rooms)

    // Mode CHAMBRES : le <select> gîte pilote le choix (activé) ; la grille nuit
    // par nuit est masquée et ses champs `lodging_night_ids` désactivés pour ne
    // pas poster un gîte concurrent. Mode GÎTE ENTIER : l'inverse.
    if (this.hasLodgingSelectPanelTarget) this.lodgingSelectPanelTarget.classList.toggle("hidden", !rooms)
    if (this.hasLodgingSelectTarget) this.lodgingSelectTarget.disabled = !rooms
    if (this.hasLodgingGridHintTarget) this.lodgingGridHintTarget.classList.toggle("hidden", rooms)
    if (this.hasLodgingGridTarget) {
      this.lodgingGridTarget.classList.toggle("hidden", rooms)
      this.lodgingGridTarget
        .querySelectorAll('input[name$="[lodging_night_ids][]"]')
        .forEach((input) => (input.disabled = rooms))
    }

    this.syncRoomVisibility()
  }

  // N'affiche que le groupe de chambres du gîte sélectionné, et seulement en mode
  // chambres. Décoche les chambres des gîtes masqués pour ne pas soumettre des
  // chambres d'un autre gîte (le serveur les filtrerait de toute façon).
  syncRoomVisibility() {
    if (!this.hasRoomsGroupTarget) return
    const rooms = this.bookingMode() === "rooms"
    const lodgingId = this.element.querySelector('[name="stay[lodging_id]"]')?.value || ""

    this.roomsGroupTargets.forEach((group) => {
      const match = rooms && group.dataset.lodgingId === lodgingId
      group.classList.toggle("hidden", !match)
      if (!match) {
        group.querySelectorAll('input[type="checkbox"]').forEach((cb) => (cb.checked = false))
      }
    })
  }

  bookingMode() {
    return (
      this.element.querySelector('input[name="stay[booking_type]"]:checked')?.value || "lodging"
    )
  }

  toggleCustomer() {
    const mode =
      this.element.querySelector('input[name="stay[customer_mode]"]:checked')?.value ||
      "existing"
    this.togglePanel(this.existingPanelTarget, mode === "existing")
    this.togglePanel(this.newPanelTarget, mode === "new")
    this.syncOrganizationName()
  }

  // Nouveau client « Organisation » : le nom du groupe / de l'organisation est
  // OBLIGATOIRE (Michael 2026-12-14). Sans lui, la fiche client est refusée et
  // l'enregistrement échouait après coup. On bloque donc l'envoi dans le
  // navigateur, avec un message en français : `required` + `setCustomValidity`,
  // posés seulement quand le panneau « Nouveau client » est ouvert et le switch
  // sur « Organisation » — un champ masqué requis bloquerait le formulaire sans
  // que personne puisse le voir. Le serveur refuse aussi (`Draft#organization_name_missing?`).
  syncOrganizationName() {
    if (!this.hasOrgNameTarget || !this.hasOrgToggleTarget) return

    const mode =
      this.element.querySelector('input[name="stay[customer_mode]"]:checked')?.value ||
      "existing"
    const required = mode === "new" && this.orgToggleTarget.checked
    const input = this.orgNameTarget
    input.required = required
    input.placeholder = required ? "Nom du groupe / organisation (obligatoire)" : "Nom du groupe / organisation"
    input.setCustomValidity(
      required && input.value.trim() === ""
        ? "Indique le nom du groupe / de l'organisation (ou repasse le client en « Particulier »)."
        : ""
    )
  }

  togglePanel(panel, active) {
    if (!panel) return
    panel.classList.toggle("hidden", !active)
  }

  // Cohérence plateforme ↔ canal (epic #81, Phase 4). Choisir une plateforme OTA
  // (Airbnb / Booking.com) bascule automatiquement le canal sur « OTA ». Repasser
  // en « Réservation directe » (web) NE force le retour à « Saisie manuelle » QUE
  // si le canal était justement « ota » — on ne réécrit jamais un autre canal
  // (reservation / tally_legacy conservés en édition).
  //
  // `source`/`platform` sont désormais des groupes de RADIOS (issue parité
  // funnel) : `this.sourceTargets` / `this.platformTargets` listent les inputs.
  syncChannelFromPlatform() {
    if (!this.hasPlatformTarget || !this.hasSourceTarget) return

    const platform = this.checkedValue(this.platformTargets)
    const isOta = platform === "airbnb" || platform === "bookingdotcom"

    if (isOta) {
      this.setSourceIfPossible("ota")
    } else if (this.checkedValue(this.sourceTargets) === "ota") {
      this.setSourceIfPossible("manual")
    }
  }

  // Valeur du radio coché dans un groupe (ou "").
  checkedValue(radios) {
    return radios.find((r) => r.checked)?.value || ""
  }

  // Coche le radio canal `value` uniquement s'il existe (les options sont bornées
  // côté serveur à manual/ota + la source d'origine). No-op si déjà coché — sinon
  // on émet un `change` bouillonnant (pour le devis live et la cohérence).
  setSourceIfPossible(value) {
    const radio = this.sourceTargets.find((r) => r.value === value)
    if (!radio || radio.checked) return
    radio.checked = true
    radio.dispatchEvent(new Event("change", { bubbles: true }))
  }
}
