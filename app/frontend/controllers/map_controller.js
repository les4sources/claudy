import { Controller } from '@hotwired/stimulus';

// Le pont entre les fiches de la carte encore remplies par Rails (Turbo Frames)
// et l'écran React : `click->map#closePanel` & co appellent le moteur posé sur
// l'élément par `useMapEngine`. À retirer quand toutes les fiches seront en React.
export default class extends Controller {
  get engine() {
    return this.element.mapEngine;
  }

  closePanel() {
    this.engine?.closePanel();
  }

  pickPlant(event) {
    this.engine?.pickPlant({ ...event.currentTarget.dataset });
  }

  movePlant(event) {
    this.engine?.movePlant({ ...event.currentTarget.dataset });
  }

  gpsPlacePlant(event) {
    this.engine?.gpsPlacePlant({ ...event.currentTarget.dataset });
  }

  placePlantFromPanel(event) {
    this.engine?.placePlantFromPanel({ ...event.currentTarget.dataset });
  }

  focusObservation(event) {
    this.engine?.focusObservation(event.currentTarget.dataset.featureId);
  }

  focusBioindicator(event) {
    this.engine?.focusBioindicator(event.currentTarget.dataset.featureId);
  }
}
