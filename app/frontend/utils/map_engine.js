import L from '~/utils/leaflet_global';
import '@geoman-io/leaflet-geoman-free';
import 'leaflet/dist/leaflet.css';
import '@geoman-io/leaflet-geoman-free/dist/leaflet-geoman.css';
import '~/stylesheets/map.css';
import { welcomeIcon, welcomeMarker, welcomeProperties, welcomeStyle } from '~/utils/map_welcome';
import { isPlantFeature, plantIcon, plantMarker } from '~/utils/map_plants';
import { PlantPlacement } from '~/utils/map_placement';
import {
  NETWORK_LABEL_MIN_ZOOM,
  handleNodeTypeChange,
  isNetworkFeature,
  networkNodeIcon,
  networkNodeMarker,
  networkStyle,
} from '~/utils/map_networks';
import { UnifiStatusPoller, handleUnifiEquipmentChange } from '~/utils/map_unifi';
import { CommentMode, commentMarker, isCommentFeature } from '~/utils/map_comments';
import { SketchMode } from '~/utils/map_sketches';
import { BiodiversityMode, isObservationFeature, observationMarker } from '~/utils/map_biodiversity';
import { bioindicatorMarker, bioindicatorMode, isBioindicatorFeature } from '~/utils/map_bioindicators';
import { MapSearch } from '~/utils/map_search';
import { syncPointLabel } from '~/utils/map_labels';
import { MeasureTool } from '~/utils/map_measure';
import { GeoportailInfo } from '~/utils/map_geoportail';

// Style de la couche Gestion (phase 2) : polygones `forest` remplis à 25 %,
// accès en pointillés `bark`, points en marqueur rond. Couleurs du thème
// Tailwind (`tailwind.config.js`).
const FOREST = '#0B3D3A';
const BARK = '#8A6F47';
// Carte du jour (phase 3) : `ember` du thème pour l'occupé, `forest-tint` pour
// le libre, hachures des deux pour une arrivée ou un départ.
const EMBER = '#C97B3D';
const FOREST_TINT = '#E4EEEA';
const HATCH_ID = 'map-venue-hatch';
const VENUE_KINDS = ['lodging', 'space'];
const LABEL_MIN_ZOOM = 18;
// Au-delà du zoom le plus fin des tuiles (`max_zoom` du fond, 20 pour
// l'ortho 2023), Leaflet agrandit les dernières tuiles : deux crans de plus
// pour poser un point au pied d'un arbre ou d'une prise.
const OVERZOOM = 2;
// Plantes (phase 7) : le pictogramme de strate apparaît un cran avant les noms.
const PLANT_GLYPH_MIN_ZOOM = 17;
// Une seule couche à la fois (Michael, 2026-09-28 : plusieurs couches
// superposées, « on s'y perd ») : on retient la dernière choisie. La clé a
// changé quand la vue par défaut est devenue celle des réseaux (Michael,
// 2026-12-17) : l'ancien choix retenu (souvent la carte du jour) ne la masque
// pas, chacun repart une fois de l'Eau.
const ACTIVE_LAYER_KEY = 'claudy.map.layer.active.v2';
// Valeur retenue quand on a choisi « Aucune » couche.
const NO_LAYER = 'none';

// Le moteur de la carte du domaine (epic #348) : Leaflet, les couches, les modes.
//
// L'écran est en React (`components/map/shell/*`) ; Leaflet, lui, ne l'est pas.
// Le moteur tient la carte et dit à l'écran où il en est par UN état
// (`setState` → `onChange`), que React affiche. Dans l'autre sens, l'écran
// appelle les méthodes du moteur. Rien ne se lit dans le DOM du panneau.
// Le contrat (options, état, méthodes) est typé dans `map_engine.d.ts`.
//
// Tout ce que ce moteur sait de la carte arrive par `options` : l'URL des
// tuiles, l'emprise, les zooms, les couches. Rien n'est en dur ici, parce que
// les fonds sont versionnés par date (décision 11) et qu'un second vol ne doit
// demander aucune ligne de JavaScript.
export function initialState(options) {
  return {
    activeLayerId: null,
    activeKind: null,
    panelOpen: true,
    sheetOpen: false,
    editable: false,
    tool: null,
    notice: null,
    locating: false,
    relief: false,
    geoportail: [],
    monthFocus: false,
    hideResolved: false,
    date: options.date,
    unplaced: options.unplaced,
    placement: { open: false, banner: false, name: null, mode: null, hint: '', warn: false, confirm: null, last: null },
    search: { query: '', filters: {}, supported: false, active: false, pending: false, count: 0, index: -1 },
    measure: { active: false, shown: false },
    sketches: { list: [], shown: [], activeId: null, tool: 'hand', canUndo: false, status: 'saved' },
  };
}

export class MapEngine {
  // `root` : l'élément de l'écran ; `canvas` : celui que Leaflet occupe.
  constructor(root, canvas, options, onChange) {
    this.element = root;
    this.canvas = canvas;
    this.options = options;
    this.urls = options.urls;
    this.layers = options.layers;
    this.onChange = onChange;
    this.focusId = options.focusFeature;
    this.state = initialState(options);
  }

  setState(patch) {
    this.state = { ...this.state, ...patch };
    this.onChange(this.state);
  }

  // La même chose pour un pan de l'état (`placement`, `search`, `sketches`…).
  setPart(name, patch) {
    this.setState({ [name]: { ...this.state[name], ...patch } });
  }

  layer(id) {
    return this.layers.find((layer) => layer.id === String(id));
  }

  layerOfKind(kind) {
    return this.layers.find((layer) => layer.kind === kind);
  }

  // Une couche qu'on va toucher doit se voir : on l'allume si elle ne l'est pas.
  ensureLayer(id) {
    const layer = id != null && this.layer(id);
    if (layer && this.shownLayerId !== layer.id) this.setActiveLayer(layer.id, layer.kind);
  }

  frame(id) {
    return this.element.querySelector(`turbo-frame#${id}`);
  }

  start() {
    const bounds = this.options.bounds.length === 2 ? L.latLngBounds(this.options.bounds) : null;

    this.map = L.map(this.canvas, {
      center: this.options.center.length === 2 ? this.options.center : [50.3414088, 4.9078535],
      zoom: 17,
      minZoom: this.options.minZoom,
      maxZoom: this.options.maxZoom + OVERZOOM,
      // `maxBounds` avec un peu de mou : coller l'emprise au pixel près rend le
      // déplacement élastique et désagréable au doigt.
      maxBounds: bounds ? bounds.pad(0.25) : undefined,
      zoomControl: false,
      attributionControl: false,
    });

    // En HAUT à droite : en bas, le contrôle se superposait au bouton « Ma
    // position », et deux cibles tactiles qui se recouvrent sur un téléphone,
    // c'est un clic sur deux qui rate.
    L.control.zoom({ position: 'topright' }).addTo(this.map);

    this.rgbLayer = this.tileLayer('rgb').addTo(this.map);
    this.demLayer = null;

    // Vue d'arrivée : l'emprise du fond, un cran plus près (Michael,
    // 2026-09-30) — le domaine entier à l'écran laissait les objets trop petits.
    // Sans animation : la carte naît au zoom 17, un zoom animé à l'ouverture
    // (et figé dans un onglet en arrière-plan) laisserait les tuiles invisibles.
    if (bounds) {
      this.map.setView(bounds.getCenter(), this.map.getBoundsZoom(bounds) + 1, { animate: false });
    }

    this.locating = false;
    this.locationMarker = null;
    this.locationCircle = null;

    this.map.on('locationfound', (event) => this.onLocationFound(event));
    this.map.on('locationerror', () => this.onLocationError());

    this.placement = new PlantPlacement(this);
    this.unifi = new UnifiStatusPoller(this, this.urls.unifiDevices, (feature, selected) =>
      networkNodeIcon(L, feature, selected)
    );
    this.element.addEventListener('change', handleUnifiEquipmentChange);
    this.element.addEventListener('change', handleNodeTypeChange);
    // Phase 11 : le mode Commentaires (utils/map_comments.js).
    this.comments = new CommentMode(this);
    // Phase 12 : les notes manuscrites (utils/map_sketches.js).
    this.sketches = new SketchMode(this);
    // Phase 13 : le mode Biodiversité (utils/map_biodiversity.js).
    this.biodiversity = new BiodiversityMode(this);
    // Les plantes bio-indicatrices : la même mécanique, sa propre couche.
    this.bioindicators = bioindicatorMode(this);
    // Phase 14 : la recherche du mode actif (utils/map_search.js).
    this.search = new MapSearch(this);
    // Phase 14 : l'outil Mesure, dans tous les modes (utils/map_measure.js).
    this.measure = new MeasureTool(this, L);
    // L'information au clic des couches du Géoportail (utils/map_geoportail.js).
    this.geoportailInfo = new GeoportailInfo(this, L);
    this.setupFeatures();

    // Sur un téléphone, le panneau des couches ouvert couvrait les deux tiers
    // de la carte : il démarre replié, la couche active lisible dans son titre.
    if (this.narrow) this.setPanelOpen(false);

    // Leaflet mesure son conteneur au montage. Dans une page Turbo le conteneur
    // n'a pas toujours sa taille finale à ce moment-là : sans ce recalcul, la
    // carte s'affiche en tuiles grises sur un quart de l'écran.
    requestAnimationFrame(() => this.map?.invalidateSize());
  }

  destroy() {
    clearTimeout(this.noticeTimer);
    this.panelObserver?.disconnect();
    this.placement?.destroy();
    this.unifi?.stop();
    this.element.removeEventListener('change', handleUnifiEquipmentChange);
    this.element.removeEventListener('change', handleNodeTypeChange);
    this.comments?.destroy();
    this.sketches?.destroy();
    this.search?.destroy();
    this.measure?.destroy();
    this.biodiversity?.destroy();
    this.bioindicators?.destroy();
    this.geoportailInfo?.destroy();
    if (this.map) {
      this.map.remove();
      this.map = null;
    }
  }

  tileLayer(kind) {
    return L.tileLayer(this.options.tilesUrl.replace('{kind}', kind), {
      minZoom: this.options.minZoom,
      maxNativeZoom: this.options.maxZoom,
      maxZoom: this.options.maxZoom + OVERZOOM,
      // Hors de l'emprise il n'y a PAS de tuile, et c'est normal : le fond uni
      // du conteneur reste visible plutôt qu'une grille de carrés cassés.
      errorTileUrl:
        'data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7',
      bounds: this.options.bounds.length === 2 ? L.latLngBounds(this.options.bounds) : undefined,
      keepBuffer: 4,
    });
  }

  get narrow() {
    return !window.matchMedia('(min-width: 768px)').matches;
  }

  get panelOpen() {
    return this.state.panelOpen;
  }

  togglePanel() {
    this.setPanelOpen(!this.panelOpen);
  }

  setPanelOpen(open) {
    this.setState({ panelOpen: open });
  }

  // Sur un téléphone, le panneau se replie dès qu'on a choisi : c'est la carte
  // qu'on vient toucher.
  collapsePanelOnPhone() {
    if (this.narrow && this.panelOpen) this.setPanelOpen(false);
  }

  toggleRelief(on) {
    this.setState({ relief: on });
    if (on) {
      // Le relief se SUPERPOSE à l'ortho, il ne la remplace pas : à 60 %, on
      // lit encore ce qu'il y a au sol.
      this.demLayer = this.tileLayer('dem');
      this.demLayer.setOpacity(0.6);
      // Au-dessus des photos du Géoportail (z-index 2 à 4), sous ses autres couches.
      this.demLayer.setZIndex(5);
      this.demLayer.addTo(this.map);
    } else if (this.demLayer) {
      this.map.removeLayer(this.demLayer);
      this.demLayer = null;
    }
  }

  // Une couche WMS du Géoportail de Wallonie (MapGeoportailLayer), décrite dans
  // les options. Le SPW dessine chaque tuile à la demande, à n'importe quel
  // zoom, sauf les couches qu'il masque sous une échelle : celles-là portent un
  // zoom plafond, au-delà duquel Leaflet agrandit la dernière tuile dessinée.
  toggleGeoportail(key, on) {
    const layer = this.options.geoportail.find((l) => l.key === key);
    if (!layer) return;
    this.geoportailLayers ||= {};
    this.setState({ geoportail: this.state.geoportail.filter((k) => k !== key).concat(on ? [key] : []) });

    if (on && !this.geoportailLayers[key]) {
      this.geoportailLayers[key] = L.tileLayer
        .wms(layer.url, {
          layers: layer.layers,
          styles: '',
          format: 'image/png',
          transparent: true,
          version: '1.3.0',
          opacity: layer.opacity,
          zIndex: layer.zIndex,
          minZoom: this.options.minZoom,
          maxZoom: this.options.maxZoom + OVERZOOM,
          maxNativeZoom: layer.maxNativeZoom || undefined,
          keepBuffer: 4,
        })
        .addTo(this.map);
    } else if (!on && this.geoportailLayers[key]) {
      this.map.removeLayer(this.geoportailLayers[key]);
      delete this.geoportailLayers[key];
    }
  }

  toggleLocate() {
    this.locating = !this.locating;
    this.setState({ locating: this.locating });

    if (this.locating) {
      // `watch: true` : sur le terrain, la position bouge — un point figé au
      // premier relevé est pire que pas de point du tout.
      this.map.locate({ watch: true, enableHighAccuracy: true, setView: true, maxZoom: 19 });
    } else {
      this.map.stopLocate();
      this.clearLocation();
    }
  }

  onLocationFound(event) {
    this.clearLocation();
    this.locationMarker = L.circleMarker(event.latlng, {
      radius: 7,
      color: '#ffffff',
      weight: 2,
      fillColor: '#024442',
      fillOpacity: 1,
      pmIgnore: true,
    }).addTo(this.map);
    this.locationCircle = L.circle(event.latlng, {
      radius: event.accuracy,
      color: '#024442',
      weight: 1,
      fillOpacity: 0.08,
      pmIgnore: true,
    }).addTo(this.map);
  }

  onLocationError() {
    this.locating = false;
    this.setState({ locating: false });
    this.showNotice('Position indisponible : la géolocalisation est refusée ou hors de portée.');
  }

  clearLocation() {
    [this.locationMarker, this.locationCircle].forEach((layer) => {
      if (layer) this.map.removeLayer(layer);
    });
    this.locationMarker = null;
    this.locationCircle = null;
  }

  showNotice(message) {
    this.setState({ notice: message });
    clearTimeout(this.noticeTimer);
    this.noticeTimer = setTimeout(() => this.setState({ notice: null }), 4000);
  }
  // ── Couches et objets (epic #348, phase 2) ────────────────────────────────
  //
  // Chaque couche typée est un `L.geoJSON` chargé depuis
  // `/map/features.json?layer_id=…`. UNE SEULE couche est affichée à la fois :
  // la choisir dans le panneau l'affiche, masque les autres et la rend ACTIVE
  // (la barre d'outils suit son kind). La dernière choisie est retenue en
  // `localStorage`.

  async setupFeatures() {
    this.featureLayers = {};
    this.layerKinds = {};
    this.activeLayerId = null;
    this.selectedFeatureId = null;
    this.pendingLayer = null;
    this.pendingGeometry = null;

    this.geomanReady = Boolean(this.map?.pm);
    if (this.geomanReady) {
      // Pas de barre Geoman par défaut : la nôtre (44 px, au doigt) la remplace.
      this.map.pm.setGlobalOptions({ snappable: true, snapDistance: 15 });
      this.map.pm.setLang('fr');
      this.map.on('pm:create', (event) => this.onDrawCreate(event));
      this.map.on('pm:remove', (event) => this.onFeatureRemoved(event));
      this.map.on('pm:drawend', () => this.resetTools());
    }

    this.map.on('zoomend', () => this.updateLabels());
    this.map.on('click', (event) => this.onMapClick(event));
    this.updateLabels();
    this.observePanel();

    // La couche choisie la dernière fois ; sinon le réseau d'eau, vue par
    // défaut (Michael, 2026-12-17), puis le premier réseau, la carte du jour
    // et la Gestion à défaut.
    // « Aucune » choisie la dernière fois : la carte s'ouvre sans couche.
    const remembered = this.readActiveLayer();
    const initial =
      remembered === NO_LAYER
        ? null
        : this.layer(remembered) ||
          this.layers.find((layer) => layer.network === 'water') ||
          this.layerOfKind('network') ||
          this.layerOfKind('venues') ||
          this.layerOfKind('management');
    this.shownLayerId = initial ? initial.id : null;
    // Le panneau nomme la couche tout de suite ; ses outils arrivent avec elle.
    this.setState({ activeLayerId: this.shownLayerId, activeKind: initial?.kind ?? null });
    // `allSettled` : une couche qui ne se charge pas (réseau de terrain, session
    // expirée) ne doit pas empêcher les autres ni la barre d'outils d'arriver.
    await Promise.allSettled(this.layers.map((layer) => this.loadLayer(layer.id)));
    if (!this.map) return;

    // Une couche choisie pendant le chargement l'emporte sur celle d'arrivée.
    if (this.activeLayerKind === undefined) {
      if (initial) this.setActiveLayer(initial.id, initial.kind);
      else if (remembered === NO_LAYER) this.setActiveLayer(null, null);
    }

    await this.loadOccupancy();
    if (!this.map) return;
    // Après la couche active par défaut : l'objet demandé par l'URL l'emporte.
    this.focusFeature();
    if (this.options.focusPlant) this.openPanel(this.plantUrl(this.options.focusPlant));
    if (this.options.openNewPlant) this.newPlant();
  }

  onMapClick(event) {
    // Sur un téléphone, toucher la carte panneau ouvert le replie, et rien
    // d'autre : on voulait retrouver la carte, pas y poser un commentaire.
    if (this.narrow && this.panelOpen) {
      this.setPanelOpen(false);
      return;
    }
    // Pendant une mesure (phase 14), le clic pose un sommet : aucun mode ne le prend.
    if (this.measure?.active) return;
    // En mode Placement, toucher la carte pose la plante choisie.
    this.placement?.onMapClick(event);
    // En mode Commentaires, toucher la carte ouvre un nouveau commentaire.
    this.comments?.onMapClick(event);
    // En mode Biodiversité, toucher la carte ouvre un nouveau relevé.
    this.biodiversity?.onMapClick(event);
    this.bioindicators?.onMapClick(event);
    // Hors de tout mode et de tout tracé, une couche du Géoportail affichée
    // répond au clic : ce qu'elle sait de l'endroit touché, dans une bulle.
    const busy =
      this.placement?.active ||
      this.comments?.active ||
      this.biodiversity?.active ||
      this.bioindicators?.active ||
      this.sketches?.activeId ||
      this.map.pm?.globalDrawModeEnabled?.() ||
      this.map.pm?.globalEditModeEnabled?.() ||
      this.map.pm?.globalRemovalModeEnabled?.();
    if (!busy) this.geoportailInfo?.onMapClick(event);
  }

  async loadLayer(id) {
    const response = await fetch(`${this.urls.features}?layer_id=${encodeURIComponent(id)}`, {
      headers: { Accept: 'application/json' },
      credentials: 'same-origin',
    });
    if (!response.ok) return;
    const collection = await response.json();
    // La page a pu être quittée pendant le chargement.
    if (!this.map) return;

    if (this.featureLayers[id]) this.map.removeLayer(this.featureLayers[id]);

    const known = this.layer(id);
    if (known) this.layerKinds[String(id)] = known.kind;
    if (known?.kind === 'venues') this.venuesLayerId = String(id);

    const group = L.geoJSON(collection, {
      style: (feature) => this.featureStyle(feature, false),
      // Un point d'accueil porte son icône (phase 4) ; les autres restent des
      // pastilles rondes.
      pointToLayer: (feature, latlng) => {
        if (isPlantFeature(feature)) return plantMarker(L, feature, latlng);
        if (isNetworkFeature(feature)) return networkNodeMarker(L, feature, latlng);
        if (isCommentFeature(feature)) return commentMarker(L, feature, latlng);
        if (isObservationFeature(feature)) return observationMarker(L, feature, latlng);
        if (isBioindicatorFeature(feature)) return bioindicatorMarker(L, feature, latlng);
        if (this.isWelcome(feature)) return welcomeMarker(L, feature, latlng);
        return L.circleMarker(latlng, this.featureStyle(feature, false));
      },
      onEachFeature: (feature, layer) => this.bindFeature(feature, layer, id),
    });
    this.featureLayers[id] = group;

    if (this.shownLayerId === String(id)) group.addTo(this.map);
    this.ensureHatchPattern();
    this.updateLabels();
    // Une couche rechargée (enregistrement, suppression) recrée ses tracés : la
    // vue « ce mois-ci » doit les reprendre.
    this.applyMonthFocus();
    // Phase 10 : la couche Ethernet rechargée reprend ses pastilles UniFi.
    this.unifi?.sync();
    return group;
  }

  bindFeature(feature, layer, layerId) {
    layer.featureId = feature.id;
    layer.layerId = layerId;
    const name = feature.properties?.name;
    if (name) {
      // Le nom d'une plante se pose à droite de sa pastille, pas dessus.
      const plant = isPlantFeature(feature);
      // Un relevé (phase 13) et un nœud de réseau (phase 9) aussi ; le nom d'un
      // objet de réseau n'apparaît qu'au zoom 19.
      const observation = isObservationFeature(feature) || isBioindicatorFeature(feature);
      const node = isNetworkFeature(feature) && feature.geometry?.type === 'Point';
      const network = isNetworkFeature(feature) ? ' map-network-label' : '';
      const aside = plant || observation || node;
      // Un point ne montre son nom qu'au survol ou au toucher (et tant qu'il
      // est sélectionné ou trouvé par la recherche) : serrés, leurs libellés
      // permanents se recouvraient. Zones et tracés gardent le leur.
      const point = feature.geometry?.type === 'Point';
      layer.bindTooltip(name, {
        permanent: !point,
        direction: aside ? 'right' : 'center',
        offset: aside ? [4, 0] : [0, 0],
        className:
          (plant ? 'map-feature-label map-plant-label' : observation ? 'map-feature-label map-observation-label' : 'map-feature-label') +
          network +
          (point ? ' map-hover-label' : ''),
      });
      // Leaflet referme le libellé en quittant le point : on le rouvre s'il
      // est épinglé.
      if (point) layer.on('mouseout', () => syncPointLabel(layer));
    }
    layer.on('click', (event) => {
      // L'outil Mesure (phase 14) prend le clic avant tout mode.
      if (this.measure?.interceptFeatureClick(event)) return;
      // En mode Placement, un objet touché (une zone, un autre arbre) ne
      // s'ouvre pas : la plante choisie se pose là où l'on a touché.
      if (this.placement?.active) {
        L.DomEvent.stopPropagation(event);
        this.placement.onMapClick(event);
        return;
      }
      // En mode Commentaires, on commente l'endroit touché, même dans une zone.
      if (this.comments?.interceptFeatureClick(event, feature)) return;
      // En mode Biodiversité, de même : le relevé se pose là où l'on touche.
      if (this.biodiversity?.interceptFeatureClick(event, feature)) return;
      if (this.bioindicators?.interceptFeatureClick(event, feature)) return;
      // Pendant un tracé, le clic appartient à Geoman (il pose un sommet) : sans
      // cette sortie, poser un point DANS une zone ouvrait la fiche de la zone.
      if (this.map.pm?.globalDrawModeEnabled?.()) {
        // Un marqueur (nœud de réseau, plante…) ne remonte pas son clic à la
        // carte, où Geoman l'attend : on le lui passe, au centre du marqueur.
        // Un tracé commence et finit ainsi SUR un nœud, pas à côté.
        if (layer.options?.bubblingMouseEvents === false) {
          this.map.fire('click', { ...event, latlng: layer.getLatLng?.() || event.latlng });
        }
        return;
      }
      if (this.map.pm?.globalRemovalModeEnabled?.() || this.map.pm?.globalEditModeEnabled?.()) return;
      L.DomEvent.stopPropagation(event);
      if (this.isVenue(feature)) this.selectVenue(feature.id);
      else this.selectFeature(feature.id);
    });
    // Sommets déplacés ou objet glissé : la géométrie est enregistrée tout de
    // suite, et le champ caché de la fiche ouverte suit.
    layer.on('pm:edit', () => this.saveGeometry(layer));
  }

  featureStyle(feature, selected) {
    const type = feature?.geometry?.type;
    const weight = selected ? 5 : 2;
    if (this.isVenue(feature)) return this.venueStyle(feature, selected);
    if (this.isWelcome(feature)) return welcomeStyle(feature, selected);
    // Les aménagements à l'essai du relief 3D : l'eau, en bleu ; une keyline en
    // tirets violets, comme dans la vue 3D.
    const design = feature?.properties?.design?.type;
    // Masqué dans la vue 3D : un fantôme pointillé, qu'on sait où il est.
    if (design && feature.properties.design.enabled === false) return { color: '#a8a29e', weight: 2, opacity: 0.6, dashArray: '4 6', fillOpacity: 0.05 };
    if (design === 'pond') return { color: '#0369a1', weight, fillColor: '#38bdf8', fillOpacity: 0.35 };
    if (design === 'swale') return { color: '#0284c7', weight: selected ? 6 : 4, lineCap: 'round' };
    if (design === 'keyline') return { color: '#7c3aed', weight: selected ? 6 : 4, dashArray: '8 6', lineCap: 'round' };
    if (design === 'hedge') return { color: '#15803d', weight: selected ? 9 : 7, opacity: 0.8, lineCap: 'round' };
    // Réseaux (phase 9) : la couleur vient du JSON, ou de la couche active
    // pour ce qu'on dessine.
    const networkColor = feature?.properties?.color || this.layerNetworkColor(feature?.properties?.layer_id);
    if (networkColor) return networkStyle(feature, networkColor, selected);
    if (type === 'Polygon') {
      return { color: FOREST, weight, fillColor: FOREST, fillOpacity: 0.25 };
    }
    if (type === 'LineString') {
      return { color: BARK, weight: selected ? 6 : 4, dashArray: '8 8', lineCap: 'round' };
    }
    return {
      radius: selected ? 10 : 8,
      color: '#ffffff',
      weight: selected ? 4 : 2,
      fillColor: FOREST,
      fillOpacity: 1,
    };
  }

  // Les libellés n'apparaissent qu'à partir du zoom 18 : plus loin, ils
  // recouvrent la carte au lieu de l'expliquer.
  updateLabels() {
    const container = this.map.getContainer();
    container.classList.toggle('map-labels-hidden', this.map.getZoom() < LABEL_MIN_ZOOM);
    container.classList.toggle('map-plant-glyphs-hidden', this.map.getZoom() < PLANT_GLYPH_MIN_ZOOM);
    container.classList.toggle('map-network-labels-hidden', this.map.getZoom() < NETWORK_LABEL_MIN_ZOOM);
  }

  // Réseaux (phase 9) : la couleur d'une couche réseau, rien pour une
  // autre couche.
  layerNetworkColor(layerId) {
    return (layerId != null && this.layer(layerId)?.color) || null;
  }

  // N'afficher que `id` : les autres groupes quittent la carte.
  showOnlyLayer(id) {
    this.shownLayerId = id == null ? null : String(id);
    this.layers.forEach((layer) => {
      const group = this.featureLayers?.[layer.id];
      if (!group || !this.map) return;
      if (layer.id === this.shownLayerId) group.addTo(this.map);
      else this.map.removeLayer(group);
    });
    // Les éléments SVG d'une couche rallumée sont neufs : sans leurs classes.
    this.applyMonthFocus();
    // Phase 10 : masquer la couche Ethernet arrête la relecture des statuts.
    this.unifi?.sync();
  }

  // Le choix fait dans le panneau ; `null` (« Aucune ») : la carte seule.
  chooseLayer(id) {
    const layer = id == null ? null : this.layer(id);
    this.setActiveLayer(layer?.id ?? null, layer?.kind ?? null);
    this.collapsePanelOnPhone();
  }

  // `id` nul : aucune couche active, rien d'affiché, aucun mode.
  setActiveLayer(id, kind) {
    // Choisir une couche met fin au dessin en cours (phase 12).
    this.sketches?.onLayerActivated();
    this.activeLayerId = id == null ? null : String(id);
    this.activeLayerKind = kind;
    this.showOnlyLayer(this.activeLayerId);
    this.writeActiveLayer(this.activeLayerId ?? NO_LAYER);

    const editable =
      !this.options.readOnly && ['management', 'venues', 'welcome', 'network'].includes(kind) && this.geomanReady;
    this.setState({ activeLayerId: this.activeLayerId, activeKind: kind, editable });
    if (!editable) this.disableTools();
    // En lecture seule, ces modes ne s'allument pas : pas de « touchez la carte
    // pour… », pas de bouton de relevé.
    const writableKind = this.options.readOnly ? null : kind;
    this.comments?.onActivate(writableKind);
    this.biodiversity?.onActivate(writableKind);
    this.bioindicators?.onActivate(writableKind);
    // Changer de couche change de mode de recherche : la recherche s'efface.
    this.search?.onActivate(id, kind);
  }

  useTool(tool) {
    // Un outil Geoman éteint la règle (phase 14).
    this.measure?.stop();
    if (!this.geomanReady || !this.activeLayerId) return;

    const wasActive = this.state.tool === tool;
    this.disableTools();
    if (wasActive) return;

    if (tool === 'edit') {
      this.map.pm.enableGlobalEditMode({ allowSelfIntersection: false });
    } else if (tool === 'remove') {
      this.map.pm.enableGlobalRemovalMode();
    } else {
      this.map.pm.enableDraw(tool, {
        // Un tracé à la fois : sinon l'outil Point restait armé, et le clic
        // suivant remplaçait l'objet dont on remplissait la fiche.
        continueDrawing: false,
        templineStyle: { color: FOREST },
        hintlineStyle: { color: FOREST, dashArray: [5, 5] },
        pathOptions: this.featureStyle(
          {
            geometry: { type: { Polygon: 'Polygon', Line: 'LineString' }[tool] || 'Point' },
            properties: { layer_id: this.activeLayerId },
          },
          false
        ),
      });
    }
    this.setState({ tool });
  }

  disableTools() {
    if (this.geomanReady) {
      this.map.pm.disableDraw();
      if (this.map.pm.globalEditModeEnabled()) this.map.pm.disableGlobalEditMode();
      if (this.map.pm.globalRemovalModeEnabled()) this.map.pm.disableGlobalRemovalMode();
    }
    this.resetTools();
  }

  resetTools() {
    const mode = this.state.tool;
    const stillOn =
      (mode === 'edit' && this.map.pm?.globalEditModeEnabled?.()) ||
      (mode === 'remove' && this.map.pm?.globalRemovalModeEnabled?.());
    if (mode && !stillOn) this.setState({ tool: null });
  }

  // Une géométrie finie : rien n'est encore enregistré. La fiche s'ouvre avec
  // la géométrie dans son champ caché ; « Enregistrer » crée l'objet.
  onDrawCreate(event) {
    this.discardPending();
    this.pendingLayer = event.layer;
    this.pendingGeometry = event.layer.toGeoJSON().geometry;
    // Un sommet corrigé AVANT « Enregistrer » doit partir avec la fiche.
    event.layer.on('pm:edit', () => {
      this.pendingGeometry = event.layer.toGeoJSON().geometry;
      const field = this.geometryField();
      if (field) field.value = JSON.stringify(this.pendingGeometry);
    });
    // Sur une couche réseau (phase 9), un point est un nœud et une ligne un tracé.
    const kinds =
      this.activeLayerKind === 'network'
        ? { Point: 'node', LineString: 'line' }
        : { Point: 'point', LineString: 'path', Polygon: 'zone' };
    const kind = kinds[this.pendingGeometry.type] || 'point';
    this.selectedFeatureId = null;
    this.openPanel(
      `${this.urls.newFeature}?layer_id=${encodeURIComponent(this.activeLayerId)}&feature_kind=${kind}`
    );
  }

  async onFeatureRemoved(event) {
    const id = event.layer?.featureId;
    if (!id) return;
    // Geoman retire l'objet de la carte, pas de son groupe `L.geoJSON` : sans
    // ceci, décocher puis recocher la couche le faisait réapparaître.
    const layerId = event.layer.layerId;
    this.featureLayers?.[layerId]?.removeLayer(event.layer);
    const response = await this.request(`${this.featureUrl(id)}.json`, 'DELETE');
    if (!response.ok) this.loadLayer(layerId);
    if (String(this.selectedFeatureId) === String(id)) this.closePanel();
    if (event.layer?.layerId === this.venuesLayerId) this.reloadVenuesTodo();
  }

  // Les PATCH d'un même objet partent l'un après l'autre : deux déplacements
  // rapprochés ne doivent jamais être enregistrés dans le désordre.
  saveGeometry(layer) {
    if (!layer.featureId) return Promise.resolve();
    const geometry = JSON.stringify(layer.toGeoJSON().geometry);
    this.geometryQueue ||= {};
    const previous = this.geometryQueue[layer.featureId] || Promise.resolve();
    const next = previous
      .catch(() => {})
      .then(() => this.request(`${this.featureUrl(layer.featureId)}.json`, 'PATCH', { map_feature: { geometry } }));
    this.geometryQueue[layer.featureId] = next;
    return next;
  }

  selectFeature(id) {
    this.discardPending();
    this.selectedFeatureId = id;
    this.highlightSelection();
    // Le point d'une plante ouvre la fiche de la plante (phase 7).
    const plantId = this.findFeatureLayer(String(id))?.layer?.feature?.properties?.plant_id;
    this.openPanel(plantId ? this.plantUrl(plantId) : this.featureUrl(id));
  }

  plantUrl(id) {
    return this.urls.plant.replace('__ID__', encodeURIComponent(id));
  }

  placeUrl(id) {
    return this.urls.place.replace('__ID__', encodeURIComponent(id));
  }

  unplaceUrl(id) {
    return this.urls.unplace.replace('__ID__', encodeURIComponent(id));
  }

  // ── Mode Placement (phase 7) : `PlantPlacement` (utils/map_placement.js). ──

  openPlacement() {
    if (this.options.readOnly) return;
    this.placement.open();
  }

  // « Nouvelle plante » (panneau des couches, tiroir de placement) : la fiche
  // vide, dans la zone filtrée du tiroir s'il est ouvert. La couche Plantes
  // s'affiche : c'est là que la plante sera posée.
  newPlant() {
    if (this.options.readOnly) return;
    this.placement?.cancel();
    this.placement?.showPlantsLayer();
    const url = new URL(this.urls.newPlant, window.location.origin);
    const zone = this.placement?.zone;
    if (zone) url.searchParams.set('zone', zone);
    this.selectedFeatureId = null;
    this.highlightSelection();
    this.openPanel(url.pathname + url.search);
  }

  // Phase 13 : une ligne de la liste des relevés centre la carte sur le relevé
  // et ouvre sa fiche.
  focusObservation(id) {
    this.biodiversity?.focus(id);
  }

  // Une ligne de la liste des bio-indicatrices, de même.
  focusBioindicator(id) {
    this.bioindicators?.focus(id);
  }

  pickPlant(plant) {
    if (this.options.readOnly) return;
    this.placement.pick(plant);
  }

  // Depuis la fiche : « Déplacer » (glisser) et « Placer ici (GPS) » pour une
  // plante placée ; « Placer sur la carte » et « Je suis devant » sinon.
  movePlant(plant) {
    if (this.options.readOnly) return;
    this.placement.startMove(plant);
  }

  gpsPlacePlant(plant) {
    if (this.options.readOnly) return;
    if (plant.featureId) {
      this.placement.startMove(plant, { gps: true });
    } else {
      this.placement.pick(plant, { fromPanel: true });
      this.placement.startGps();
    }
  }

  placePlantFromPanel(plant) {
    if (this.options.readOnly) return;
    this.placement.pick(plant, { fromPanel: true });
  }

  highlightSelection() {
    Object.values(this.featureLayers || {}).forEach((group) => {
      group.eachLayer((layer) => {
        const selected = String(layer.featureId) === String(this.selectedFeatureId);
        if (layer.labelSelected !== selected) {
          layer.labelSelected = selected;
          syncPointLabel(layer);
        }
        if (layer.setStyle) layer.setStyle(this.featureStyle(layer.feature, selected));
        if (layer.setRadius && layer.feature?.geometry?.type === 'Point') {
          layer.setRadius(selected ? 10 : 8);
        }
        if (layer.setIcon && this.isWelcome(layer.feature)) {
          layer.setIcon(welcomeIcon(L, welcomeProperties(layer.feature).icon, selected));
        }
        // Seules les pastilles dont l'état change sont redessinées : une couche
        // de plusieurs centaines de plantes ne se recrée pas à chaque clic.
        if (layer.setIcon && isPlantFeature(layer.feature) && layer.plantSelected !== selected) {
          layer.plantSelected = selected;
          layer.setIcon(plantIcon(L, layer.feature, selected));
          layer.setZIndexOffset(selected ? 1000 : layer.feature.properties?.dead ? -100 : 0);
        }
        if (layer.setIcon && isNetworkFeature(layer.feature) && layer.networkSelected !== selected) {
          layer.networkSelected = selected;
          layer.setIcon(networkNodeIcon(L, layer.feature, selected));
          layer.setZIndexOffset(selected ? 1000 : 200);
        }
        this.comments?.highlight(layer, selected);
        this.biodiversity?.highlight(layer, selected);
        this.bioindicators?.highlight(layer, selected);
      });
    });
    // `setIcon` remplace l'élément du marqueur : la vue « ce mois-ci » doit
    // reposer ses classes.
    this.applyMonthFocus();
  }

  get featureFrame() {
    return this.frame('feature_panel');
  }

  openPanel(url) {
    // La fiche prend tout l'écran d'un téléphone : à sa fermeture, on retrouve
    // la carte, pas le panneau des couches.
    this.collapsePanelOnPhone();
    this.featureFrame.src = url;
  }

  closePanel() {
    this.discardPending();
    this.selectedFeatureId = null;
    this.highlightSelection();
    this.featureFrame.removeAttribute('src');
    this.featureFrame.innerHTML = '';
  }

  discardPending() {
    if (this.pendingLayer) this.map.removeLayer(this.pendingLayer);
    this.pendingLayer = null;
    this.pendingGeometry = null;
  }

  // La fiche vit dans une Turbo Frame que le serveur remplit (clic, création)
  // ou remplace (Turbo Stream à l'enregistrement). On l'observe pour : la
  // montrer ou la cacher selon qu'elle a du contenu, poser la géométrie d'un
  // objet neuf, et recharger la couche quand un enregistrement a réussi.
  observePanel() {
    this.panelObserver = new MutationObserver(() => this.onPanelChange());
    this.panelObserver.observe(this.featureFrame, { childList: true });
    this.onPanelChange();
  }

  onPanelChange() {
    // Objet supprimé depuis sa fiche : on le retire de la carte, où il restait
    // dessiné (et renvoyait une 404 au clic suivant).
    const deleted = this.featureFrame.querySelector('[data-feature-deleted]');
    if (deleted) {
      const layerId = deleted.dataset.layerId;
      deleted.remove();
      this.closePanel();
      if (layerId) this.loadLayer(layerId);
      this.biodiversity?.onDeleted(layerId);
      this.bioindicators?.onDeleted(layerId);
      return;
    }

    const panel = this.featureFrame.querySelector('[data-feature-panel]');
    this.setState({ sheetOpen: Boolean(panel) });
    if (!panel) return;

    // Plante créée (« Nouvelle plante ») : une de plus à placer.
    if (panel.dataset.plantCreated) {
      delete panel.dataset.plantCreated;
      this.placement?.bumpCount(1);
    }

    // Plante retirée de la carte (phase 7) : la fiche reste ouverte, son point
    // disparaît de la couche rechargée.
    if (panel.dataset.layerReload) {
      const layerId = panel.dataset.layerReload;
      delete panel.dataset.layerReload;
      this.selectedFeatureId = null;
      this.placement?.bumpCount(1);
      this.loadLayer(layerId).then(() => this.highlightSelection());
      return;
    }

    const field = this.geometryField();
    if (field && !field.value && this.pendingGeometry) field.value = JSON.stringify(this.pendingGeometry);

    if (panel.dataset.featureSaved === 'true' && panel.dataset.featureId) {
      // Enregistré : l'objet vit désormais dans la couche rechargée, le tracé
      // provisoire n'a plus de raison d'être.
      const id = panel.dataset.featureId;
      delete panel.dataset.featureSaved;
      this.discardPending();
      this.biodiversity?.onSaved(panel);
      this.bioindicators?.onSaved(panel);
      this.selectedFeatureId = id;
      // La couche de l'objet enregistré, pas forcément la couche active ; si
      // c'est celle des lieux, l'occupation et la liste « À tracer » suivent.
      const layerId = panel.dataset.layerId || this.activeLayerId;
      this.loadLayer(layerId).then(async () => {
        if (String(layerId) === this.venuesLayerId) {
          await this.loadOccupancy();
          this.reloadVenuesTodo();
        }
        this.highlightSelection();
      });
    }
  }

  geometryField() {
    return this.featureFrame?.querySelector("[data-role='feature-geometry']");
  }

  // La liste « À tracer » des gîtes et salles, sous la couche des lieux.
  reloadVenuesTodo() {
    this.frame('map_venues_todo')?.reload();
  }

  featureUrl(id) {
    return `${this.urls.features.replace(/\.json$/, '')}/${id}`;
  }

  async request(url, method, body) {
    const token = document.querySelector('meta[name="csrf-token"]')?.content;
    const response = await fetch(url, {
      method,
      credentials: 'same-origin',
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
        'X-CSRF-Token': token || '',
      },
      body: body ? JSON.stringify(body) : undefined,
    });
    if (!response.ok) this.showNotice("L'enregistrement a échoué : recharge la page.");
    return response;
  }

  // ── Carnet de gestion (epic #348, phase 6) ────────────────────────────────
  //
  // `/map?feature=<id>` : le lien du carnet. La carte se centre sur l'objet,
  // rallume et active sa couche, et ouvre sa fiche. Le serveur ne transmet que
  // l'id d'un objet vivant ; un objet absent des couches chargées (couche en
  // échec réseau) est ignoré sans bruit.

  focusFeature() {
    const id = this.focusId ? String(this.focusId) : null;
    const found = id && this.findFeatureLayer(id);
    if (!found) return;
    const { layer, layerId } = found;

    const kind = this.layerKinds[String(layerId)];
    if (kind) this.setActiveLayer(layerId, kind);

    // Sur grand écran, le panneau des couches couvre la gauche, la barre
    // d'outils le haut, la barre de date le bas et la fiche la droite : l'objet
    // se centre dans ce qui reste visible.
    const wide = window.matchMedia('(min-width: 768px)').matches;
    const padding = {
      paddingTopLeft: wide ? [300, 90] : [40, 40],
      paddingBottomRight: wide ? [420, 110] : [40, 40],
      maxZoom: 19,
    };
    if (layer.getBounds) this.map.fitBounds(layer.getBounds(), padding);
    else if (layer.getLatLng) this.map.setView(layer.getLatLng(), Math.max(this.map.getZoom(), 19));

    if (this.isVenue(layer.feature)) this.selectVenue(layer.featureId);
    else this.selectFeature(layer.featureId);
  }

  findFeatureLayer(id) {
    for (const [layerId, group] of Object.entries(this.featureLayers || {})) {
      let match = null;
      group.eachLayer((layer) => {
        if (String(layer.featureId) === id) match = layer;
      });
      if (match) return { layer: match, layerId };
    }
    return null;
  }

  // Vue « ce mois-ci » : les objets porteurs d'une tâche du mois en cours
  // ressortent, les autres s'estompent (préfigure la recherche, phase 14). Des
  // classes CSS plutôt que `setStyle` : la sélection d'un objet réécrit son
  // style, elle ne touche pas à ses classes.
  async toggleMonthFocus(on) {
    this.setState({ monthFocus: on });
    this.monthFocus = null;
    if (on) {
      const response = await fetch(this.urls.currentTasks, {
        headers: { Accept: 'application/json' },
        credentials: 'same-origin',
      });
      if (!response.ok) {
        this.setState({ monthFocus: false });
        this.showNotice('Les tâches du mois ne se chargent pas : réessaie.');
        return;
      }
      const data = await response.json();
      // Décochée pendant le chargement : on n'applique rien.
      if (!this.state.monthFocus || !this.map) return;
      this.monthFocus = new Set((data.feature_ids || []).map(String));
      if (this.monthFocus.size === 0) this.showNotice(`Aucune tâche en ${String(data.month_name).toLowerCase()}.`);
    }
    this.applyMonthFocus();
  }

  applyMonthFocus() {
    const focus = this.monthFocus;
    Object.values(this.featureLayers || {}).forEach((group) => {
      group.eachLayer((layer) => {
        const inFocus = Boolean(focus) && focus.has(String(layer.featureId));
        const dimmed = Boolean(focus) && !inFocus;
        const element = layer.getElement?.();
        if (element) {
          element.classList.toggle('map-month-task', inFocus);
          element.classList.toggle('map-month-dimmed', dimmed);
        }
        layer.getTooltip?.()?.getElement?.()?.classList.toggle('map-month-dimmed', dimmed);
      });
    });
    // Mêmes éléments recréés, même besoin pour la recherche (phase 14) et
    // pour le filtre des listes de relevés.
    this.search?.apply();
    this.biodiversity?.applyFilter();
    this.bioindicators?.applyFilter();
  }

  // ── Carte du jour (epic #348, phase 3) ────────────────────────────────────
  //
  // Les gîtes et salles tracés (couche `venues`) sont colorés selon leur
  // occupation au jour affiché, lue sur `/map/occupancy.json?date=…`. Le jour
  // vit dans l'URL (`?date=`) : un rechargement ou un lien partagé retombent
  // sur le même jour.

  isVenue(feature) {
    return VENUE_KINDS.includes(feature?.properties?.feature_kind);
  }

  // Un objet de la couche Accueil (phase 4) : zone colorée selon l'accès, point
  // à icône. La couche se reconnaît à son kind, noté au chargement.
  isWelcome(feature) {
    const layerId = feature?.properties?.layer_id;
    return layerId != null && this.layerKinds?.[String(layerId)] === 'welcome';
  }

  venueStyle(feature, selected) {
    const state = this.occupancy?.[feature.id]?.state;
    const weight = selected ? 5 : 2;
    if (state === 'occupied') {
      return { color: EMBER, weight, fillColor: EMBER, fillOpacity: 0.55 };
    }
    if (state === 'turnover') {
      return { color: EMBER, weight, fillColor: `url(#${HATCH_ID})`, fillOpacity: 0.9 };
    }
    // Libre, ou pas encore relié à un gîte : le vert pâle du thème.
    return { color: FOREST, weight, fillColor: FOREST_TINT, fillOpacity: 0.6, dashArray: state ? null : '6 4' };
  }

  // Leaflet dessine les objets dans UN svg : on y pose une fois le motif de
  // hachures qu'une arrivée ou un départ utilise comme remplissage.
  ensureHatchPattern() {
    const svg = this.map.getPanes().overlayPane.querySelector('svg');
    if (!svg || svg.querySelector(`#${HATCH_ID}`)) return;

    const ns = 'http://www.w3.org/2000/svg';
    let defs = svg.querySelector('defs');
    if (!defs) {
      defs = document.createElementNS(ns, 'defs');
      svg.insertBefore(defs, svg.firstChild);
    }
    const pattern = document.createElementNS(ns, 'pattern');
    pattern.setAttribute('id', HATCH_ID);
    pattern.setAttribute('patternUnits', 'userSpaceOnUse');
    pattern.setAttribute('width', '10');
    pattern.setAttribute('height', '10');
    pattern.setAttribute('patternTransform', 'rotate(45)');
    const background = document.createElementNS(ns, 'rect');
    background.setAttribute('width', '10');
    background.setAttribute('height', '10');
    background.setAttribute('fill', FOREST_TINT);
    const stripe = document.createElementNS(ns, 'rect');
    stripe.setAttribute('width', '5');
    stripe.setAttribute('height', '10');
    stripe.setAttribute('fill', EMBER);
    pattern.append(background, stripe);
    defs.appendChild(pattern);
  }

  async loadOccupancy() {
    const date = this.dateValue;
    const response = await fetch(`${this.urls.occupancy}?date=${encodeURIComponent(date)}`, {
      headers: { Accept: 'application/json' },
      credentials: 'same-origin',
    });
    // Un clic rapide sur « jour suivant » : seule la réponse du dernier jour
    // demandé a le droit de colorer la carte.
    if (!response.ok || date !== this.dateValue) return;
    const payload = await response.json();
    this.occupancy = payload.states || {};
    this.highlightSelection();
  }

  selectVenue(id) {
    this.discardPending();
    this.selectedFeatureId = id;
    this.highlightSelection();
    this.openPanel(this.venueUrl(id));
  }

  venueUrl(id) {
    return `${this.urls.venue.replace('__ID__', encodeURIComponent(id))}?date=${encodeURIComponent(this.dateValue)}`;
  }

  get dateValue() {
    return this.state.date;
  }

  shiftDate(days) {
    const date = this.parseDate(this.dateValue);
    date.setUTCDate(date.getUTCDate() + days);
    this.setDate(date.toISOString().slice(0, 10));
  }

  setDate(iso) {
    if (!iso || iso === this.dateValue) return;
    this.setState({ date: iso });

    const url = new URL(window.location.href);
    if (iso === this.options.today) url.searchParams.delete('date');
    else url.searchParams.set('date', iso);
    window.history.replaceState(window.history.state, '', url);

    this.loadOccupancy();
    this.search?.onDateChange();

    // Le panneau d'un gîte ouvert suit le jour affiché.
    const panel = this.featureFrame.querySelector('[data-venue-panel]');
    if (panel && this.selectedFeatureId) this.openPanel(this.venueUrl(this.selectedFeatureId));
  }

  // Les dates sont des jours, pas des instants : tout se calcule en UTC pour
  // qu'un changement d'heure ne fasse jamais sauter ou doubler un jour.
  parseDate(iso) {
    const [year, month, day] = iso.split('-').map(Number);
    return new Date(Date.UTC(year, month - 1, day));
  }

  readActiveLayer() {
    try {
      return window.localStorage.getItem(ACTIVE_LAYER_KEY);
    } catch {
      return null;
    }
  }

  writeActiveLayer(id) {
    try {
      window.localStorage.setItem(ACTIVE_LAYER_KEY, String(id));
    } catch {
      // Navigation privée ou stockage plein : l'état ne survit pas, rien de grave.
    }
  }
}
