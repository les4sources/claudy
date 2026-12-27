// La recherche de la carte (epic #348, phase 14).
//
// Un champ en tête du panneau, PROPRE au mode actif (décision 10 : pas de
// recherche globale) : la couche active dit où l'on cherche, le placeholder dit
// quoi. La recherche se fait côté serveur (`GET /map/search?mode=…&q=…`, JSON
// d'identifiants) : ce qu'on cherche ne vit pas toujours dans le GeoJSON chargé
// (libellés des tâches, messages d'un fil, espèce d'une plante, client du jour).
//
// Effet : les objets trouvés s'ALLUMENT (opacité pleine, halo `ember`, libellé
// forcé même sous le zoom 18) et le reste de la couche s'ESTOMPE à 25 %. Des
// classes CSS plutôt que `setStyle`, comme la vue « ce mois-ci » : la sélection
// réécrit le style d'un tracé, pas ses classes. Le contrôleur rappelle `apply()`
// chaque fois qu'il recrée des éléments (rechargement de couche, `setIcon`).
//
// Entrée : centre sur le premier résultat et ouvre sa fiche ; ‹ › (ou ↑ ↓)
// passent au précédent / suivant ; Échap efface ; changer de couche efface.
//
// Ce module tient l'état de la recherche ; le contrôleur `map` lui prête sa
// carte, ses couches (`featureLayers`, `findFeatureLayer`), sa sélection
// (`selectFeature`, `selectVenue`, `isVenue`) et sa date (`dateValue`).

import { syncPointLabel } from '~/utils/map_labels';

const DEBOUNCE_MS = 250;

// Les modes où l'on cherche, les mêmes que `Maps::Search`. Le libellé du champ
// et l'affichage sont dans `components/map/shell/Search`.
const KINDS = ['management', 'plants', 'network', 'comments', 'biodiversity', 'venues', 'welcome'];

export class MapSearch {
  constructor(controller) {
    this.c = controller;
    this.kind = null;
    this.layerId = null;
    this.query = '';
    this.values = {};
    this.hits = null; // Set des ids allumés, ou null sans recherche.
    this.results = [];
    this.index = -1;
    this.timer = null;
    this.sequence = 0;
    this.update();
  }

  setQuery(query) {
    this.query = query;
    this.schedule();
  }

  setFilter(name, value) {
    this.values = { ...this.values, [name]: value };
    this.run();
  }

  destroy() {
    clearTimeout(this.timer);
  }

  get active() {
    return this.hits !== null;
  }

  // La couche active change : la recherche repart de zéro, dans le nouveau mode.
  onActivate(layerId, kind) {
    const changed = String(layerId) !== String(this.layerId) || kind !== this.kind;
    this.layerId = layerId == null ? null : String(layerId);
    this.kind = kind;
    if (changed) this.clear();
    this.update();
  }

  // Le jour affiché change : le client présent n'est plus le même.
  onDateChange() {
    if (this.active && this.kind === 'venues') this.run();
  }

  supported() {
    return KINDS.includes(this.kind);
  }

  filters() {
    if (this.kind !== 'plants') return {};
    return Object.fromEntries(
      Object.entries(this.values).filter(([, value]) => value)
    );
  }

  hasCriteria() {
    return Boolean(this.query.trim()) || Object.keys(this.filters()).length > 0;
  }

  schedule() {
    clearTimeout(this.timer);
    this.timer = setTimeout(() => this.run(), DEBOUNCE_MS);
    this.update();
  }

  async run() {
    clearTimeout(this.timer);
    this.timer = null;
    if (!this.supported() || !this.hasCriteria()) {
      this.reset();
      return;
    }
    const params = new URLSearchParams({ mode: this.kind, q: this.query.trim() });
    if (this.kind === 'network' && this.layerId) params.set('layer_id', this.layerId);
    if (this.kind === 'venues' && this.c.dateValue) params.set('date', this.c.dateValue);
    Object.entries(this.filters()).forEach(([key, value]) => params.set(key, value));

    // Une réponse lente ne doit pas écraser une saisie plus récente.
    const sequence = ++this.sequence;
    let data;
    try {
      const response = await fetch(`${this.c.urls.search}?${params}`, {
        headers: { Accept: 'application/json' },
        credentials: 'same-origin',
      });
      if (!response.ok) throw new Error(String(response.status));
      data = await response.json();
    } catch {
      if (sequence === this.sequence) this.c.showNotice('La recherche ne répond pas : réessaie.');
      return;
    }
    if (sequence !== this.sequence || !this.c.map || data.mode !== this.kind) return;

    this.results = (data.feature_ids || []).map(String);
    this.hits = new Set(this.results);
    this.index = -1;
    this.apply();
    this.update();
  }

  keydown(event) {
    if (event.key === 'Escape') {
      event.preventDefault();
      this.clear();
    } else if (event.key === 'Enter') {
      event.preventDefault();
      // La saisie n'est peut-être pas encore partie : on n'attend pas le délai.
      if (this.timer) this.run().then(() => this.goTo(0));
      else this.goTo(0);
    } else if (event.key === 'ArrowDown' && this.results.length) {
      event.preventDefault();
      this.step(1);
    } else if (event.key === 'ArrowUp' && this.results.length) {
      event.preventDefault();
      this.step(-1);
    }
  }

  step(delta) {
    if (!this.results.length) return;
    const count = this.results.length;
    this.goTo(this.index < 0 ? (delta > 0 ? 0 : count - 1) : (this.index + delta + count) % count);
  }

  // Centre la carte sur le n-ième résultat et ouvre sa fiche — la même
  // mécanique que `/map?feature=<id>` (focusFeature).
  goTo(index) {
    const id = this.results[index];
    const found = id && this.c.findFeatureLayer(id);
    if (!found) return;
    this.index = index;
    const { layer } = found;
    const wide = window.matchMedia('(min-width: 768px)').matches;
    const padding = {
      paddingTopLeft: wide ? [300, 90] : [40, 40],
      paddingBottomRight: wide ? [420, 110] : [40, 40],
      maxZoom: 19,
    };
    if (layer.getBounds) this.c.map.fitBounds(layer.getBounds(), padding);
    else if (layer.getLatLng) this.c.map.setView(layer.getLatLng(), Math.max(this.c.map.getZoom(), 19));
    if (this.c.isVenue(layer.feature)) this.c.selectVenue(layer.featureId);
    else this.c.selectFeature(layer.featureId);
    this.update();
  }

  // Efface la saisie, les filtres et l'effet sur la carte.
  clear() {
    clearTimeout(this.timer);
    this.timer = null;
    this.sequence++;
    this.query = '';
    this.values = {};
    this.reset();
  }

  reset() {
    this.timer = null;
    this.hits = null;
    this.results = [];
    this.index = -1;
    this.apply();
    this.update();
  }

  // Pose (ou retire) les classes sur les éléments de la couche active. Les
  // autres couches ne sont pas touchées : la recherche est celle du mode.
  apply() {
    Object.entries(this.c.featureLayers || {}).forEach(([layerId, group]) => {
      const searched = this.active && String(layerId) === this.layerId;
      group.eachLayer((layer) => {
        const hit = searched && this.hits.has(String(layer.featureId));
        const dimmed = searched && !hit;
        const element = layer.getElement?.();
        if (element) {
          element.classList.toggle('map-search-hit', hit);
          element.classList.toggle('map-search-dimmed', dimmed);
        }
        // Un point trouvé garde son nom affiché, même sans survol.
        if (layer.labelSearchHit !== hit) {
          layer.labelSearchHit = hit;
          syncPointLabel(layer);
        }
        const tooltip = layer.getTooltip?.()?.getElement?.();
        if (tooltip) {
          tooltip.classList.toggle('map-search-label', hit);
          tooltip.classList.toggle('map-search-dimmed', dimmed);
        }
        // Un résultat passe devant ses voisins estompés.
        if (hit && layer.bringToFront) layer.bringToFront();
      });
    });
  }

  update() {
    this.c.setState({
      search: {
        query: this.query,
        filters: this.values,
        supported: this.supported(),
        active: this.active,
        pending: Boolean(this.timer),
        count: this.results.length,
        index: this.index,
      },
    });
  }
}
