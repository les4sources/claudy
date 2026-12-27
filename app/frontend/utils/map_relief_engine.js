import { decodeGrid, downsample, analyzeDrainage, RainSimulation } from './map_relief_hydro'
import { sunPosition, shadowMask, sunHours } from './map_relief_sun'
import {
  slopeAspect, spreadAccumulation, wetnessIndex, frostRisk, boxBlur, towards, wetnessClass, frostClass,
} from './map_relief_station'
import { traceContour, applyDesigns, downsampleDesigned, HEDGE_SOIL } from './map_relief_design'
import { formatArea, formatDepth, formatHour, formatHours, formatMinutes, formatNumber, formatVolume } from './map_relief_format'

// Le moteur de la vue 3D du relief et du ruissellement (`/map/relief`). L'écran
// est en React (`components/map/relief`) : le moteur publie un état
// (`ReliefState`, contrat dans `map_relief_engine.d.ts`), React l'affiche et lui
// demande des gestes. Ni l'un ni l'autre ne touche au DOM de l'autre.
//
// Le MNT arrive en binaire (`grid.bin`, voir `Maps::Terrain`), la scène three.js
// se charge en `import()` dynamique, puis tout se calcule dans le navigateur :
// axes d'écoulement et cuvettes une fois pour toutes (~0,3 s), la pluie pas à
// pas tant qu'elle tourne. Rien ne repart vers le serveur.
//
// Le soleil se calcule sur le modèle de SURFACE (arbres et toits compris) :
// l'ombre à l'heure choisie (~20 ms), ou les heures de soleil direct de toute
// une journée (~0,7 s, 96 positions du soleil).
//
// La simulation tourne sur une grille de 2 m (quatre fois moins de mailles que
// le relief à 1 m) : une averse d'une heure s'y joue en une quinzaine de
// secondes, et la lame d'eau reste fine à l'échelle d'un talweg.

const SIM_FACTOR = 2
// Une pluie réelle dure des heures, voire des jours : sa simulation tourne sur une
// grille de 4 m et des pas de 1 s, seize fois plus vite qu'à 2 m.
const SIM_FACTOR_LONG = 4
const SIM_DT_LONG = 1
const SIM_DT = 0.5
// Seuil des axes d'écoulement : une maille qui draine au moins 0,2 ha.
const AXIS_THRESHOLD = 2000
const FRAME_BUDGET_MS = 11

const HYPSOMETRY = [
  [0, [47, 107, 58]],
  [0.25, [127, 174, 90]],
  [0.5, [216, 199, 122]],
  [0.75, [176, 125, 79]],
  [1, [241, 238, 230]],
]

// Le domaine, pour la position du soleil. Les ombres ne bougent pas d'un mètre
// sur l'emprise de la grille : un seul point suffit.
const SITE = { lat: 50.3414, lng: 4.9078 }

// Heures de soleil : du peu (indigo) au plein soleil (jaune).
const SUN_RAMP = [
  [0, [30, 27, 75]],
  [0.33, [109, 40, 217]],
  [0.66, [245, 158, 11]],
  [1, [253, 224, 71]],
]

// Hauteur au-dessus du sol : herbe, arbustes, petits arbres, grands arbres.
const CANOPY_RAMP = [
  [0, [231, 222, 196]],
  [0.04, [190, 214, 140]],
  [0.15, [106, 168, 79]],
  [0.4, [39, 110, 52]],
  [1, [12, 54, 28]],
]
const CANOPY_MAX = 30

// Les fonds de « station » : de quoi placer les espèces.
const WETNESS_RAMP = [
  [0, [236, 224, 190]],
  [0.35, [200, 210, 140]],
  [0.55, [110, 175, 100]],
  [0.75, [40, 140, 140]],
  [1, [30, 70, 160]],
]
const FROST_RAMP = [
  [0, [244, 239, 228]],
  [0.33, [205, 222, 240]],
  [0.66, [130, 160, 225]],
  [1, [70, 60, 170]],
]
// Les fonds tirés de la « station » : pente, humidité, gel, occupation du sol.
const STATION_BASES = ['aspect', 'landcover', 'wetness', 'frost']

// L'occupation du sol (codes WalOUS 2023) : ce que le sol boit (mm/h) et ce
// qu'il peut contenir avant d'être saturé (mm). Ordres de grandeur des modèles
// de ruissellement (sols limoneux à limono-caillouteux du Condroz), pas des
// mesures sur le domaine.
const LANDCOVER = {
  1: { label: 'revêtement', rate: 1, storage: 1, color: [120, 120, 120] },
  2: { label: 'bâti', rate: 0, storage: 0, color: [190, 70, 60] },
  3: { label: 'rail', rate: 10, storage: 30, color: [90, 80, 90] },
  4: { label: 'sol nu', rate: 5, storage: 25, color: [196, 160, 110] },
  5: { label: 'eau', rate: 0, storage: 0, color: [40, 110, 200] },
  6: { label: 'culture', rate: 8, storage: 40, color: [230, 200, 90] },
  7: { label: 'prairie', rate: 15, storage: 50, color: [150, 200, 100] },
  8: { label: 'résineux', rate: 30, storage: 70, color: [30, 90, 60] },
  9: { label: 'feuillus', rate: 50, storage: 80, color: [60, 130, 60] },
  80: { label: 'jeunes résineux', rate: 20, storage: 60, color: [90, 140, 100] },
  90: { label: 'jeunes feuillus', rate: 30, storage: 60, color: [120, 170, 90] },
}
const LANDCOVER_UNKNOWN = { label: 'inconnu', rate: 15, storage: 50, color: [210, 205, 190] }
// L'état du sol au départ : part de la réserve déjà pleine.
const SOIL_STATES = { dry: 0.1, normal: 0.5, wet: 0.9 }

// Les aménagements à l'essai : couleurs sur le terrain, et comment les tracer.
export const DESIGN_COLORS = { swale: '#0284c7', keyline: '#7c3aed', pond: '#0369a1', hedge: '#15803d' }
const DESIGN_HINTS = {
  swale: 'Clique le début de la baissière sur le terrain, puis vers où elle doit s\'étendre : elle suit la courbe de niveau.',
  keyline: 'Clique le départ (le point haut), puis vers où l\'eau doit aller : la ligne descend doucement le long de la pente.',
  pond: 'Clique le centre de la mare sur le terrain.',
  hedge: 'Clique le début de la haie, puis vers où elle s\'étend : elle suit la courbe de niveau. Sur une pente raide, elle freine et boit l\'eau sans terrassement.',
}

const LAYER_COLORS = { venues: '#f59e0b', management: '#fafaf9', welcome: '#a3e635' }

// Le deuxième clic d'un ouvrage en longueur.
const NEXT_HINTS = {
  swale: 'Maintenant, clique vers où la baissière doit s\'étendre.',
  keyline: 'Maintenant, clique vers où l\'eau doit aller.',
  hedge: 'Maintenant, clique vers où la haie doit s\'étendre.',
}

// D'où vient la taille adulte d'une plante.
const SIZE_SOURCES = {
  plant: 'Taille saisie sur la fiche',
  species: 'Taille d\'après l\'espèce et la conduite',
  stratum: 'Taille type de la strate',
}

// Le curseur de l'heure, en minutes depuis minuit : de 5h à 22h.
export const SUN_HOURS = { min: 300, max: 1320 }

export function initialState(options) {
  return {
    loading: 'Chargement du relief…',
    failure: null,
    // Ce que les fichiers installés permettent ; le moteur corrige si l'un d'eux
    // ne se charge pas.
    hasSurface: Boolean(options.urls.surface),
    hasLandcover: Boolean(options.urls.landcover),
    settings: {
      base: 'ortho', exaggeration: 2.5, contour: 5, axes: true, hollows: true, features: true, particles: true,
      intensity: 30, duration: 60, infiltration: 10, speed: 4,
      sunMode: 'off', sunDate: '06-21', sunHour: 840, solidSurface: false,
      width: 2, depth: 0.5, berm: 0.4, grade: 1, radius: 5, pondDepth: 1.5, hedgeWidth: 5, hedgeBerm: 0,
      soilState: 'normal', rainSource: 'typical', realDate: '2021-07-13', realDays: 3, plantMode: 'off', plantFilter: 'all',
    },
    plants: { total: 0, planned: 0 },
    sun: { status: '', daylight: null, playing: false },
    tool: null,
    designHint: '',
    designs: [],
    rain: { playing: false, time: 0, summary: '', stats: [], comparison: null, real: { status: '', series: [], cursor: 0 } },
    niva: { placing: false, active: false, low: false, bar: false, camera: 'chase', night: false, hud: null },
    probe: null,
  }
}

export class ReliefEngine {
  constructor(viewport, options, onChange) {
    this.viewport = viewport
    this.options = options
    this.urls = options.urls
    this.meta = options.meta
    this.onChange = onChange
    this.state = initialState(options)
    this.features = []
    this.designs = []
    this.resetNivaInput()
  }

  get settings() { return this.state.settings }

  setState(patch) {
    if (this.disposed) return
    this.state = { ...this.state, ...patch }
    this.onChange(this.state)
  }

  // La même chose pour un pan de l'état (`settings`, `sun`, `rain`, `niva`…).
  setPart(name, patch) {
    this.setState({ [name]: { ...this.state[name], ...patch } })
  }

  set(patch) {
    this.setPart('settings', patch)
  }

  async start() {
    try {
      await this.load()
    } catch (error) {
      console.error(error)
      this.setState({ loading: null, failure: `Le relief n'a pas pu s'afficher : ${error.message}` })
    }
  }

  destroy() {
    this.disposed = true
    clearInterval(this.dayTimer)
    clearTimeout(this.blocksTimer)
    this.unbindNivaKeys()
    this.scene?.dispose()
  }

  async load() {
    const [response, surfaceResponse, landcoverResponse, { ReliefScene, createNivaState, stepNiva }] = await Promise.all([
      fetch(this.urls.grid, { credentials: 'same-origin' }),
      this.urls.surface ? fetch(this.urls.surface, { credentials: 'same-origin' }).catch(() => null) : null,
      this.urls.landcover ? fetch(this.urls.landcover, { credentials: 'same-origin' }).catch(() => null) : null,
      import('./map_relief_scene'),
    ])
    if (!response.ok) throw new Error(`grille indisponible (${response.status})`)
    const { meta } = this
    const full = decodeGrid(await response.arrayBuffer(), meta)
    // Sans modèle de surface, les ombres tombent du seul relief.
    this.surface = surfaceResponse?.ok
      ? decodeGrid(await surfaceResponse.arrayBuffer(), { ...meta, ...this.options.surfaceMeta })
      : null
    // L'occupation du sol (un octet par maille) : sans elle, le sol boit
    // partout pareil, au rythme choisi à la main.
    this.landcover = landcoverResponse?.ok ? new Uint8Array(await landcoverResponse.arrayBuffer()) : null
    if (this.disposed) return
    this.setState({ hasSurface: Boolean(this.surface), hasLandcover: Boolean(this.landcover) })

    // Sur un petit écran, le maillage passe à 2 m : 190 000 sommets au lieu de
    // 750 000, la différence ne se voit pas sur un téléphone.
    const meshFactor = window.matchMedia('(max-width: 767px)').matches ? 2 : 1
    const mesh = downsample(full, meta.cols, meta.rows, meshFactor)
    let zMin = Infinity
    let zMax = -Infinity
    for (const z of full) { if (z < zMin) zMin = z; if (z > zMax) zMax = z }
    this.full = { heights: full, cols: meta.cols, rows: meta.rows }
    this.meshFactor = meshFactor
    this.zRange = [zMin, zMax]
    this.scene = new ReliefScene(this.viewport, {
      heights: mesh.heights, cols: mesh.cols, rows: mesh.rows, cellSize: meta.cellSizeM * meshFactor,
      zBase: Math.floor(zMin) - 1, zMid: (zMin + zMax) / 2,
    })
    this.scene.setExaggeration(this.settings.exaggeration)
    this.scene.setContourInterval(this.settings.contour)
    this.nivaApi = { createNivaState, stepNiva }
    this.scene.onFrame = () => this.tick()
    this.bindPicking()

    this.setLoading('Calcul des axes d\'écoulement…')
    this.designs = await this.fetchDesigns()
    await nextPaint()
    if (this.disposed) return
    this.reshape({ keepMesh: !this.designs.length })
    // Après `reshape` : les capacités des ouvrages sont calculées.
    this.publishDesigns()
    this.publishRain()
    this.hypsometryTexture = this.scene.canvasTexture(this.hypsometryCanvas())
    await this.applyBase()
    this.drawOverlay()
    this.setLoading(null)
    this.loadFeatures()
    this.loadPlants()
  }

  // ---- Réglages de la vue ---------------------------------------------------

  async setBase(base) {
    this.set({ base })
    await this.applyBase()
  }

  async applyBase() {
    const base = this.settings.base
    if (base === 'blocks') return this.renderBlocks()
    this.scene.hideBlocks()
    if (STATION_BASES.includes(base)) {
      await this.ensureStation()
      this.stationTextures ||= {}
      this.stationTextures[base] ||= this.scene.canvasTexture(this.stationCanvas(base))
      return this.scene.setBaseTexture(this.stationTextures[base])
    }
    if (base === 'canopy' && this.surface) {
      this.canopyTexture ||= this.scene.canvasTexture(this.canopyCanvas())
      return this.scene.setBaseTexture(this.canopyTexture)
    }
    if (base === 'ortho' && this.urls.texture) {
      this.orthoTexture ||= await this.scene.loadImageTexture(this.urls.texture).catch(() => null)
      if (this.orthoTexture) return this.scene.setBaseTexture(this.orthoTexture)
    }
    this.scene.setBaseTexture(this.hypsometryTexture)
  }

  // Le relief en blocs de 2 m (4 m sur petit écran) : ~0,4 s de construction,
  // refaite quand le terrain creusé ou l'exagération changent.
  async renderBlocks() {
    const cell = this.meta.cellSizeM
    const { exaggeration } = this.settings
    const ground = this.ground || this.full.heights
    if (this.blocksBuilt?.ground === ground && this.blocksBuilt.exaggeration === exaggeration) {
      return this.scene.showBlocks(this.blocksBuilt.input)
    }
    this.setLoading('Construction des blocs…')
    await nextPaint()
    const input = {
      ground, original: this.full.heights, surface: this.surface, landcover: this.landcover,
      cols: this.full.cols, rows: this.full.rows, cell, block: 2 * this.meshFactor * cell, exaggeration,
    }
    this.scene.showBlocks(input)
    this.blocksBuilt = { ground, exaggeration, input }
    this.setLoading(null)
  }

  // Pente, exposition, humidité et gel : ~1 s de calcul, fait une fois, à la
  // première demande (un fond de station ou un clic sur le terrain).
  async ensureStation() {
    if (this.station) return this.station
    this.setLoading('Calcul de la station (pente, humidité, gel)…')
    await nextPaint()
    const { cols, rows } = this.full
    const heights = this.ground
    const cell = this.meta.cellSizeM
    const { slope, aspect } = slopeAspect(heights, cols, rows, cell)
    const spread = spreadAccumulation(this.drainage, cols, rows, cell)
    const wetness = boxBlur(wetnessIndex(spread, slope, cell), cols, rows, 2)
    const frost = boxBlur(frostRisk(heights, this.drainage), cols, rows, 2)
    this.station = { slope, aspect, wetness, frost, spread }
    this.setLoading(null)
    return this.station
  }

  stationCanvas(kind) {
    const { cols, rows } = this.full
    const { slope, aspect, wetness, frost } = this.station
    const canvas = document.createElement('canvas')
    canvas.width = cols
    canvas.height = rows
    const context = canvas.getContext('2d')
    const image = context.createImageData(cols, rows)
    const data = image.data
    for (let i = 0; i < cols * rows; i++) {
      let color
      if (kind === 'aspect') {
        // Du nord (bleu) au sud (orangé) en passant par l'est et l'ouest
        // (neutres) ; une pente faible tire vers le gris.
        const southness = -Math.cos(aspect[i])
        const strength = Math.min(1, Math.tan(slope[i]) / 0.25)
        const tone = southness >= 0 ? [232, 119, 46] : [59, 111, 182]
        const neutral = [222, 216, 200]
        const t = Math.abs(southness) * strength
        color = neutral.map((v, j) => Math.round(v + (tone[j] - v) * t))
      } else if (kind === 'landcover') {
        color = this.landcover ? (LANDCOVER[this.landcover[i]] || LANDCOVER_UNKNOWN).color : LANDCOVER_UNKNOWN.color
      } else if (kind === 'wetness') {
        color = ramp((wetness[i] - 3) / 9, WETNESS_RAMP)
      } else {
        color = ramp(frost[i], FROST_RAMP)
      }
      data[i * 4] = color[0]
      data[i * 4 + 1] = color[1]
      data[i * 4 + 2] = color[2]
      data[i * 4 + 3] = 255
    }
    context.putImageData(image, 0, 0)
    return canvas
  }

  setExaggeration(exaggeration) {
    this.set({ exaggeration })
    this.scene?.setExaggeration(exaggeration)
    if (this.settings.solidSurface) this.applySurfaceHeights()
    // Des blocs cubiques à toute exagération : on reconstruit, une fois le
    // curseur posé.
    if (this.settings.base === 'blocks') {
      clearTimeout(this.blocksTimer)
      this.blocksTimer = setTimeout(() => this.renderBlocks(), 250)
    }
  }

  setContour(contour) {
    this.set({ contour })
    this.scene?.setContourInterval(contour)
  }

  // Les calques posés sur le relief : axes, cuvettes, objets de la carte, traceurs.
  toggle(key, on) {
    this.set({ [key]: on })
    if (key === 'particles') {
      if (this.scene) this.scene.particlesOn = on
      return
    }
    this.drawOverlay()
  }

  resetView() {
    this.scene?.resetView()
  }

  // ---- Le soleil ------------------------------------------------------------

  setSunMode(sunMode) {
    this.set({ sunMode })
    this.stopDay()
    this.renderSun()
  }

  setSunDate(sunDate) {
    this.set({ sunDate })
    this.dayHours = null
    this.renderSun()
  }

  setSunHour(sunHour) {
    this.set({ sunHour })
    this.renderSun()
  }

  // Le maillage montre les arbres et les toits, ou le terrain nu.
  toggleSurface(solidSurface) {
    this.set({ solidSurface })
    this.applySurfaceHeights()
  }

  // Le terrain est exagéré, les arbres et les toits non : le groupe de la scène
  // multiplie toute hauteur par l'exagération, on divise donc d'avance ce qui
  // dépasse du sol. Un chêne de 30 m reste un chêne de 30 m sur un relief ×3.
  applySurfaceHeights() {
    if (!this.scene) return
    const ground = this.ground || this.full.heights
    let heights = ground
    if (this.surface && this.settings.solidSurface) {
      const { exaggeration } = this.settings
      const original = this.full.heights
      heights = new Float32Array(ground.length)
      for (let i = 0; i < ground.length; i++) heights[i] = ground[i] + (this.surface[i] - original[i]) / exaggeration
    }
    this.scene.setHeights(downsample(heights, this.full.cols, this.full.rows, this.meshFactor).heights)
  }

  // « Faire passer la journée » : l'heure avance de 10 min tous les dixièmes
  // de seconde, du lever au coucher.
  toggleDay() {
    if (this.dayTimer) return this.stopDay()
    if (this.settings.sunMode !== 'instant') this.set({ sunMode: 'instant' })
    if (this.settings.sunHour >= SUN_HOURS.max) this.set({ sunHour: SUN_HOURS.min })
    this.dayTimer = setInterval(() => {
      const next = this.settings.sunHour + 10
      if (next > SUN_HOURS.max) return this.stopDay()
      this.setSunHour(next)
    }, 100)
    this.setPart('sun', { playing: true })
  }

  stopDay() {
    clearInterval(this.dayTimer)
    this.dayTimer = null
    this.setPart('sun', { playing: false })
  }

  sunDay() {
    const today = new Date()
    if (this.settings.sunDate === 'today') return new Date(today.getFullYear(), today.getMonth(), today.getDate())
    const [month, day] = this.settings.sunDate.split('-').map(Number)
    return new Date(today.getFullYear(), month - 1, day)
  }

  sunInstant() {
    const minutes = this.settings.sunHour
    const day = this.sunDay()
    return new Date(day.getFullYear(), day.getMonth(), day.getDate(), Math.floor(minutes / 60), minutes % 60)
  }

  async renderSun() {
    if (!this.scene) return
    const mode = this.settings.sunMode
    const { cols, rows } = this.full
    const surface = this.surface || this.full.heights
    if (mode === 'off') {
      this.scene.setSun(null)
      this.scene.setSunTint(null)
      this.setPart('sun', { status: '' })
      return
    }
    if (mode === 'instant') {
      const sun = sunPosition(this.sunInstant(), SITE.lat, SITE.lng)
      this.scene.setSun(sun)
      if (sun.altitude <= 0) {
        this.setPart('sun', { status: 'Le soleil est couché.' })
        this.lastMask = null
        return this.scene.setSunTint(this.uniformTint([20, 24, 48, 120]), cols, rows)
      }
      this.maskBuffer ||= new Uint8Array(cols * rows)
      this.levelBuffer ||= new Float32Array(cols * rows)
      const mask = shadowMask(surface, cols, rows, this.meta.cellSizeM, sun, this.maskBuffer, this.levelBuffer)
      this.lastMask = mask
      const tint = this.tintBuffer()
      let shaded = 0
      for (let i = 0; i < mask.length; i++) {
        const o = i * 4
        if (mask[i]) { tint[o + 3] = 0; continue }
        shaded++
        tint[o] = 18; tint[o + 1] = 22; tint[o + 2] = 58; tint[o + 3] = 175
      }
      this.scene.setSunTint(tint, cols, rows)
      this.setPart('sun', { status: `Soleil à ${Math.round(sun.altitude / (Math.PI / 180))}° au-dessus de l'horizon, ${compass(sun.azimuth)} ; ${Math.round(shaded / mask.length * 100)} % de la zone à l'ombre.` })
      return
    }
    // Les heures de soleil de la journée : calculées une fois par date.
    this.scene.setSun(null)
    if (!this.dayHours || this.dayHours.date !== this.settings.sunDate) {
      const date = this.settings.sunDate
      this.setPart('sun', { status: 'Calcul des heures de soleil…' })
      const result = await sunHours(surface, cols, rows, this.meta.cellSizeM, SITE.lat, SITE.lng, this.sunDay(), {
        onProgress: (f) => this.setPart('sun', { status: `Calcul des heures de soleil… ${Math.round(f * 100)} %` }),
      })
      if (this.settings.sunDate !== date || this.settings.sunMode !== 'hours') return
      this.dayHours = { ...result, date }
    }
    const { hours, daylight } = this.dayHours
    const tint = this.tintBuffer()
    for (let i = 0; i < hours.length; i++) {
      const [r, g, b] = ramp(hours[i] / daylight, SUN_RAMP)
      const o = i * 4
      tint[o] = r; tint[o + 1] = g; tint[o + 2] = b; tint[o + 3] = 175
    }
    this.scene.setSunTint(tint, cols, rows)
    this.setPart('sun', { daylight, status: `Jour de ${formatHours(daylight)} : chaque mètre carré est teinté selon ses heures de soleil direct.` })
  }

  tintBuffer() {
    const size = this.full.cols * this.full.rows * 4
    if (this.tint?.length !== size) this.tint = new Uint8Array(size)
    return this.tint
  }

  uniformTint([r, g, b, a]) {
    const tint = this.tintBuffer()
    for (let o = 0; o < tint.length; o += 4) { tint[o] = r; tint[o + 1] = g; tint[o + 2] = b; tint[o + 3] = a }
    return tint
  }

  canopyCanvas() {
    const { heights, cols, rows } = this.full
    const canvas = document.createElement('canvas')
    canvas.width = cols
    canvas.height = rows
    const context = canvas.getContext('2d')
    const image = context.createImageData(cols, rows)
    for (let i = 0; i < heights.length; i++) {
      const [r, g, b] = ramp(Math.max(0, this.surface[i] - heights[i]) / CANOPY_MAX, CANOPY_RAMP)
      image.data[i * 4] = r
      image.data[i * 4 + 1] = g
      image.data[i * 4 + 2] = b
      image.data[i * 4 + 3] = 255
    }
    context.putImageData(image, 0, 0)
    return canvas
  }

  // ---- Les aménagements à l'essai -------------------------------------------

  // Le relief creusé des aménagements, et tout ce qui en dépend : maillage,
  // axes d'écoulement, station, simulations. ~0,4 s.
  reshape({ keepMesh = false } = {}) {
    const { heights, cols, rows } = this.full
    const cell = this.meta.cellSizeM
    // Un aménagement masqué ne creuse rien : il reste dans la liste, sans effet.
    this.designs.filter((design) => design.enabled === false).forEach((design) => {
      design.cells = null
      design.simCells = []
      design.capacity = 0
    })
    const active = this.designs.filter((design) => design.enabled !== false)
    if (active.length) {
      const result = applyDesigns(heights, cols, rows, cell, active)
      this.ground = result.heights
      result.footprints.forEach((footprint) => {
        const design = this.designs.find((d) => d.id === footprint.id)
        if (!design) return
        design.capacity = footprint.capacity
        design.cells = footprint.cells
        design.hedge = !!footprint.hedge
        design.simCells = null
      })
    } else {
      this.ground = heights
    }
    if (!keepMesh) this.applySurfaceHeights()
    if (this.settings.base === 'blocks') this.renderBlocks()
    this.drainage = analyzeDrainage(this.ground, cols, rows, cell)
    this.station = null
    this.stationTextures = null
    if (this.simulation) {
      this.buildSimulations()
      this.scene.clearWater()
    }
  }

  // Deux simulations côte à côte : le terrain creusé, et le terrain actuel
  // pour comparer (seulement s'il y a des aménagements).
  buildSimulations() {
    const { heights, cols, rows } = this.full
    const factor = this.simFactor
    const cell = this.meta.cellSizeM * factor
    const base = downsample(heights, cols, rows, factor)
    const designed = this.activeDesigns.length ? downsampleDesigned(heights, this.ground, cols, rows, factor) : base.heights
    this.baseSoilMaps = this.buildSoilMaps(base.cols, base.rows, factor, null)
    this.soilMaps = this.buildSoilMaps(base.cols, base.rows, factor, this.hedgeMask())
    this.domainCells = null
    this.designs.forEach((design) => { design.simCells = design.cells ? this.toSimCells(design.cells) : [] })
    this.simulation = new RainSimulation(designed, base.cols, base.rows, cell, this.simOptions())
    this.baseline = this.activeDesigns.length ? new RainSimulation(base.heights, base.cols, base.rows, cell, this.simOptions(true)) : null
    // Le relief a changé : la pluie repart de zéro, à la main.
    this.setPart('rain', { playing: false })
    this.publishRain()
  }

  get activeDesigns() { return this.designs.filter((design) => design.enabled !== false) }

  toSimCells(cells) {
    const { cols } = this.full
    const factor = this.simFactor
    const simCols = Math.floor(cols / factor)
    const set = new Set()
    for (const i of cells) {
      const c = i % cols
      const r = (i - c) / cols
      set.add(Math.floor(r / factor) * simCols + Math.floor(c / factor))
    }
    return [...set]
  }

  // L'eau présente dans l'empreinte d'un ouvrage (m³).
  designWater(design) {
    const sim = this.simulation
    if (!sim || !design.simCells) return 0
    const area = sim.cellSize * sim.cellSize
    let volume = 0
    for (const i of design.simCells) volume += sim.depth[i] * area
    return volume
  }

  // Reprendre l'outil en main le range.
  chooseTool(tool) {
    this.pending = null
    this.setState({ tool: this.state.tool === tool ? null : tool, designHint: '' })
    this.setState({ designHint: this.state.tool ? DESIGN_HINTS[this.state.tool] : '' })
    this.drawOverlay()
  }

  setDesignOption(key, value) {
    this.set({ [key]: value })
  }

  // Un clic sur le terrain, outil en main : le centre d'une mare, ou les deux
  // points d'une baissière / keyline.
  async placeDesign(event) {
    const hit = this.scene.pick(event)
    if (!hit) return
    const cell = this.meta.cellSizeM
    const point = { x: hit.col * this.meshFactor * cell, y: hit.row * this.meshFactor * cell }
    const { heights, cols, rows } = this.full
    const { tool } = this.state
    let design
    if (tool === 'pond') {
      design = { type: 'pond', center: point, radius: this.settings.radius, depth: this.settings.pondDepth, berm: 0.3 }
    } else if (!this.pending) {
      this.pending = point
      this.setState({ designHint: NEXT_HINTS[tool] })
      this.drawOverlay()
      return
    } else {
      const grade = tool === 'keyline' ? this.settings.grade : 0
      const trace = traceContour(heights, cols, rows, cell, this.pending, point, { grade })
      this.pending = null
      if (trace.length < 3) {
        this.setState({ designHint: 'Trop court ou sur un replat : reclique un départ ailleurs.' })
        this.drawOverlay()
        return
      }
      design = tool === 'hedge'
        ? { type: 'hedge', points: trace.points, width: this.settings.hedgeWidth, berm: this.settings.hedgeBerm, grade: 0,
            length: trace.length }
        : { type: tool, points: trace.points, width: this.settings.width, depth: this.settings.depth,
            berm: this.settings.berm, grade, length: trace.length }
    }
    this.setState({ designHint: 'Enregistrement…' })
    try {
      const saved = await this.saveDesign(design)
      this.designs.push(saved)
      this.setState({ designHint: `${saved.name} posée. ${DESIGN_HINTS[tool]}` })
    } catch (error) {
      this.setState({ designHint: `Pas enregistré : ${error.message}` })
      return
    }
    await this.refreshTerrain()
  }

  // Un aménagement posé, masqué ou retiré : le relief se recreuse, puis tout ce
  // qui en dépend se redessine.
  async refreshTerrain() {
    this.setLoading('Mise à jour du relief…')
    await nextPaint()
    if (this.disposed) return
    this.reshape()
    await this.applyBase()
    this.drawOverlay()
    this.publishDesigns()
    this.setLoading(null)
  }

  // Le serveur ; `false` et un mot à l'écran quand il refuse ou ne répond pas.
  async designRequest(id, method, body) {
    const response = await fetch(`${this.urls.designs}/${id}`, {
      method, credentials: 'same-origin',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json', 'X-CSRF-Token': csrfToken() },
      body: body && JSON.stringify(body),
    }).catch(() => null)
    if (!response?.ok) this.setState({ designHint: 'Pas enregistré. Réessaie dans un instant.' })
    return Boolean(response?.ok)
  }

  async removeDesign(id) {
    if (!(await this.designRequest(id, 'DELETE'))) return
    this.clearHighlight()
    this.designs = this.designs.filter((design) => design.id !== id)
    await this.refreshTerrain()
  }

  async fetchDesigns() {
    try {
      const response = await fetch(this.urls.designs, { headers: { Accept: 'application/json' }, credentials: 'same-origin' })
      if (!response.ok) return []
      const collection = await response.json()
      return (collection.features || []).map((feature) => this.fromFeature(feature)).filter(Boolean)
    } catch {
      return []
    }
  }

  async saveDesign(design) {
    const body = {
      design: {
        type: design.type,
        geometry: JSON.stringify(this.toGeometry(design)),
        width: design.width, depth: design.depth, berm: design.berm, grade: design.grade, radius: design.radius,
        center: design.center ? this.toLngLat(design.center) : undefined,
      },
    }
    const response = await fetch(this.urls.designs, {
      method: 'POST', credentials: 'same-origin',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json', 'X-CSRF-Token': csrfToken() },
      body: JSON.stringify(body),
    })
    const json = await response.json().catch(() => ({}))
    if (!response.ok) throw new Error((json.errors || [response.status]).join(', '))
    return this.fromFeature(json)
  }

  // GeoJSON ↔ aménagement en mètres sur la grille.
  fromFeature(feature) {
    const props = feature.properties || {}
    const design = props.design || {}
    if (!design.type) return null
    const base = { id: feature.id, name: props.name, type: design.type, width: design.width, depth: design.depth, enabled: design.enabled !== false,
                   berm: design.berm, grade: design.grade || 0, radius: design.radius }
    if (design.type === 'pond') {
      const center = design.center || polygonCenter(feature.geometry)
      return center ? { ...base, center: this.toGrid(center) } : null
    }
    const coordinates = feature.geometry?.coordinates || []
    const points = coordinates.map((position) => this.toGrid(position))
    // Le niveau visé de chaque point : la pente de la keyline depuis le départ.
    const { heights, cols, rows } = this.full
    const cell = this.meta.cellSizeM
    let travelled = 0
    const z0 = points.length ? heightFromGrid(heights, cols, rows, cell, points[0]) : 0
    points.forEach((point, k) => {
      if (k) travelled += Math.hypot(point.x - points[k - 1].x, point.y - points[k - 1].y)
      point.z = z0 - ((design.grade || 0) / 100) * travelled
    })
    return { ...base, points, length: travelled }
  }

  toGeometry(design) {
    if (design.type === 'pond') {
      const ring = []
      for (let k = 0; k <= 32; k++) {
        const angle = (k % 32) / 32 * Math.PI * 2
        ring.push(this.toLngLat({ x: design.center.x + Math.cos(angle) * design.radius,
                                  y: design.center.y + Math.sin(angle) * design.radius }))
      }
      return { type: 'Polygon', coordinates: [ring] }
    }
    return { type: 'LineString', coordinates: design.points.map((point) => this.toLngLat(point)) }
  }

  toLngLat({ x, y }) {
    const { meta } = this
    const mx = meta.west + (x / meta.cellSizeM) * meta.step
    const my = meta.north - (y / meta.cellSizeM) * meta.step
    const radius = 6378137
    const lng = (mx / radius) * 180 / Math.PI
    const lat = (2 * Math.atan(Math.exp(my / radius)) - Math.PI / 2) * 180 / Math.PI
    return [Number(lng.toFixed(7)), Number(lat.toFixed(7))]
  }

  toGrid([lng, lat]) {
    const { meta } = this
    const [mx, my] = toMercator(lat, lng)
    return { x: ((mx - meta.west) / meta.step) * meta.cellSizeM, y: ((meta.north - my) / meta.step) * meta.cellSizeM }
  }

  drawDesigns(context, canvas) {
    const { meta } = this
    const sx = canvas.width / ((meta.cols - 1) * meta.cellSizeM)
    const sy = canvas.height / ((meta.rows - 1) * meta.cellSizeM)
    context.save()
    context.lineCap = 'round'
    context.lineJoin = 'round'
    // Le survolé d'abord, sous les autres : un halo jaune large, même s'il est masqué.
    const highlighted = this.designs.find((design) => design.id === this.highlightId)
    if (highlighted) this.drawHalo(context, highlighted, sx, sy)
    for (const design of this.designs) {
      if (design.enabled === false) continue
      context.strokeStyle = DESIGN_COLORS[design.type]
      context.fillStyle = DESIGN_COLORS[design.type]
      if (design.type === 'pond') {
        context.globalAlpha = 0.35
        context.beginPath()
        context.ellipse(design.center.x * sx, design.center.y * sy, design.radius * sx, design.radius * sy, 0, 0, Math.PI * 2)
        context.fill()
        context.globalAlpha = 1
        context.strokeStyle = '#ffffff'
        context.lineWidth = 7
        context.stroke()
        context.strokeStyle = DESIGN_COLORS.pond
        context.lineWidth = 4
        context.stroke()
        continue
      }
      // Une haie : une bande verte de sa largeur, ponctuée d'arbres tous les 3 m.
      if (design.type === 'hedge') {
        const band = Math.max(4, (design.width || 5) * sx)
        // Un liseré clair d'abord : vert sur vert, la bande se perdait dans la prairie.
        const trace = () => {
          context.beginPath()
          design.points.forEach((point, k) => {
            if (k === 0) context.moveTo(point.x * sx, point.y * sy)
            else context.lineTo(point.x * sx, point.y * sy)
          })
        }
        context.globalAlpha = 0.85
        context.strokeStyle = '#fef9c3'
        context.lineWidth = band + 5
        trace()
        context.stroke()
        context.globalAlpha = 0.85
        context.strokeStyle = DESIGN_COLORS.hedge
        context.lineWidth = band
        trace()
        context.stroke()
        context.globalAlpha = 1
        context.fillStyle = '#14532d'
        design.points.forEach((point, k) => {
          if (k % 3) return
          context.beginPath()
          context.arc(point.x * sx, point.y * sy, Math.max(3, band * 0.3), 0, Math.PI * 2)
          context.fill()
        })
        continue
      }
      // Un liseré blanc sous le trait : lisible sur l'ortho comme sur les fonds
      // de station.
      const width = Math.max(6, (design.width || 2) * sx)
      const path = () => {
        context.beginPath()
        design.points.forEach((point, k) => {
          if (k === 0) context.moveTo(point.x * sx, point.y * sy)
          else context.lineTo(point.x * sx, point.y * sy)
        })
      }
      context.globalAlpha = 0.9
      context.strokeStyle = '#ffffff'
      context.lineWidth = width + 4
      path()
      context.stroke()
      context.globalAlpha = 1
      context.strokeStyle = DESIGN_COLORS[design.type]
      context.lineWidth = width
      context.setLineDash(design.type === 'keyline' ? [14, 8] : [])
      path()
      context.stroke()
      context.setLineDash([])
      // Une keyline mène l'eau : une pointe à son extrémité basse.
      if (design.type === 'keyline' && design.points.length > 1) {
        const a = design.points[design.points.length - 2]
        const b = design.points[design.points.length - 1]
        const angle = Math.atan2((b.y - a.y) * sy, (b.x - a.x) * sx)
        context.beginPath()
        context.moveTo(b.x * sx + Math.cos(angle) * 10, b.y * sy + Math.sin(angle) * 10)
        context.lineTo(b.x * sx + Math.cos(angle + 2.5) * 10, b.y * sy + Math.sin(angle + 2.5) * 10)
        context.lineTo(b.x * sx + Math.cos(angle - 2.5) * 10, b.y * sy + Math.sin(angle - 2.5) * 10)
        context.closePath()
        context.fill()
      }
    }
    if (this.pending) {
      context.globalAlpha = 1
      context.fillStyle = '#f97316'
      context.beginPath()
      context.arc(this.pending.x * sx, this.pending.y * sy, 7, 0, Math.PI * 2)
      context.fill()
    }
    context.restore()
  }

  drawHalo(context, design, sx, sy) {
    context.save()
    context.strokeStyle = '#facc15'
    context.globalAlpha = 0.95
    context.lineCap = 'round'
    context.lineJoin = 'round'
    if (design.type === 'pond') {
      context.lineWidth = 14
      context.beginPath()
      context.ellipse(design.center.x * sx, design.center.y * sy, (design.radius + 2) * sx, (design.radius + 2) * sy, 0, 0, Math.PI * 2)
      context.stroke()
    } else {
      context.lineWidth = Math.max(16, (design.width || 2) * sx + 14)
      context.beginPath()
      design.points.forEach((point, k) => {
        if (k === 0) context.moveTo(point.x * sx, point.y * sy)
        else context.lineTo(point.x * sx, point.y * sy)
      })
      context.stroke()
    }
    context.restore()
  }

  // Le survol d'un aménagement dans la liste : halo sur le terrain et balise.
  highlightDesign(id) {
    if (this.highlightId === id) return
    this.highlightId = id
    const design = this.designs.find((d) => d.id === id)
    if (design) this.scene?.setBeacon(this.designAnchor(design))
    this.drawOverlay()
  }

  clearHighlight() {
    if (this.highlightId == null) return
    this.highlightId = null
    this.scene?.setBeacon(null)
    this.drawOverlay()
  }

  // Le point où planter la balise : le centre d'une mare, le milieu d'une ligne.
  designAnchor(design) {
    const point = design.type === 'pond' ? design.center : design.points[Math.floor(design.points.length / 2)]
    const { cols, rows } = this.full
    const cell = this.meta.cellSizeM
    const c = Math.min(cols - 1, Math.max(0, Math.round(point.x / cell)))
    const r = Math.min(rows - 1, Math.max(0, Math.round(point.y / cell)))
    return { x: point.x, z: point.y, ground: this.full.heights[r * cols + c], size: design.radius || design.width || 4 }
  }

  // Masquer / réafficher sans supprimer : enregistré (on le retrouve au
  // rechargement), et le relief simulé est recalculé sans lui.
  async toggleDesign(id) {
    const design = this.designs.find((d) => d.id === id)
    if (!design) return
    const enabled = design.enabled === false
    if (!(await this.designRequest(id, 'PATCH', { design: { enabled } }))) return
    design.enabled = enabled
    await this.refreshTerrain()
  }

  publishDesigns() {
    const raining = this.simulation && this.simulation.time > 0
    this.setState({
      designs: this.designs.map((design) => ({
        id: design.id, name: design.name || '', type: design.type, enabled: design.enabled !== false,
        length: design.length || 0, width: design.width, depth: design.depth, grade: design.grade, radius: design.radius,
        capacity: design.capacity || 0, water: raining ? this.designWater(design) : null,
      })),
    })
  }

  // ---- Les plantes nourricières ----------------------------------------------

  // Les plantes PLACÉES (un point dans la couche Plantes), avec leurs
  // dimensions adultes calculées côté serveur (espèce + conduite, ou saisie).
  async loadPlants() {
    if (!this.options.plantsLayer) return
    try {
      const url = `${this.urls.features}?layer_id=${encodeURIComponent(this.options.plantsLayer)}`
      const response = await fetch(url, { headers: { Accept: 'application/json' }, credentials: 'same-origin' })
      if (!response.ok) return
      const collection = await response.json()
      const { cols, rows } = this.full
      const cell = this.meta.cellSizeM
      this.allPlants = (collection.features || [])
        .filter((feature) => feature.geometry?.type === 'Point' && !feature.properties?.dead)
        .map((feature) => {
          const p = feature.properties
          const { x, y } = this.toGrid(feature.geometry.coordinates)
          const c = Math.min(cols - 1, Math.max(0, Math.round(x / cell)))
          const r = Math.min(rows - 1, Math.max(0, Math.round(y / cell)))
          return {
            id: p.plant_id, name: p.name, species: p.species, status: p.status, planned: !!p.planned,
            stratum: p.stratum, height: p.mature?.height || 8, spread: p.mature?.spread || 6, source: p.mature?.source,
            x, z: y, ground: this.full.heights[r * cols + c],
          }
        })
        .filter((plant) => plant.x >= 0 && plant.z >= 0 && plant.x <= (cols - 1) * cell && plant.z <= (rows - 1) * cell)
    } catch {
      this.allPlants = []
    }
    this.applyPlants()
  }

  setPlantMode(plantMode) {
    this.set({ plantMode })
    this.applyPlants()
  }

  setPlantFilter(plantFilter) {
    this.set({ plantFilter })
    this.applyPlants()
  }

  applyPlants() {
    if (!this.scene) return
    const { plantFilter, plantMode } = this.settings
    const all = this.allPlants || []
    this.shownPlants = all.filter((plant) => plantFilter === 'all' || (plantFilter === 'planned') === plant.planned)
    this.scene.setPlants(this.shownPlants, plantMode)
    this.setState({ plants: { total: all.length, planned: all.filter((plant) => plant.planned).length } })
  }

  plantProbe(index) {
    const plant = this.shownPlants?.[index]
    if (!plant) return false
    this.setState({
      probe: {
        title: plant.name || 'Plante',
        lines: [
          plant.species,
          `${plant.planned ? 'En projet' : 'En place'} · à maturité ${formatNumber(plant.height, 1)} m de haut, ${formatNumber(plant.spread, 1)} m d'envergure`,
          SIZE_SOURCES[plant.source],
        ].filter(Boolean),
        plantId: plant.id,
      },
    })
    return true
  }

  // ---- La pluie -------------------------------------------------------------

  setRain(key, value) {
    this.set({ [key]: value })
    // Sans occupation du sol, le rythme choisi est celui de toutes les mailles.
    if (key === 'infiltration' && this.simulation) this.buildSimulations()
    this.simulation?.setOptions(this.simOptions())
    this.baseline?.setOptions(this.simOptions(true))
    this.publishRain()
  }

  // `baseline` : les options du terrain actuel, sans le sol des haies.
  simOptions(baseline = false) {
    const { intensity, duration, infiltration, soilState, rainSource } = this.settings
    const maps = baseline ? this.baseSoilMaps : this.soilMaps
    return {
      intensity, duration, infiltration,
      infiltrationMap: maps?.rate || null,
      storageMap: maps?.storage || null,
      initialFill: SOIL_STATES[soilState] ?? 0.5,
      series: rainSource === 'real' ? this.realRain?.series || [] : null,
    }
  }

  get simFactor() { return this.settings.rainSource === 'real' ? SIM_FACTOR_LONG : SIM_FACTOR }
  get simDt() { return this.settings.rainSource === 'real' ? SIM_DT_LONG : SIM_DT }

  // Ce que le sol boit et peut contenir, par maille de simulation : la
  // moyenne des classes d'occupation du bloc. Sans occupation du sol, le
  // rythme choisi à la main partout et une réserve de 50 mm.
  // Les mailles (1 m) plantées en haie sur courbe.
  hedgeMask() {
    const hedges = this.designs.filter((design) => design.hedge && design.cells)
    if (!hedges.length) return null
    const mask = new Uint8Array(this.full.cols * this.full.rows)
    hedges.forEach((design) => design.cells.forEach((i) => { mask[i] = 1 }))
    return mask
  }

  buildSoilMaps(simCols, simRows, factor, hedges = null) {
    const n = simCols * simRows
    const rate = new Float32Array(n)
    const storage = new Float32Array(n)
    const { cols } = this.full
    for (let r = 0; r < simRows; r++) {
      for (let c = 0; c < simCols; c++) {
        let rateSum = 0
        let storageSum = 0
        for (let dr = 0; dr < factor; dr++) {
          for (let dc = 0; dc < factor; dc++) {
            const i = (r * factor + dr) * cols + c * factor + dc
            const kind = hedges?.[i] ? HEDGE_SOIL
              : this.landcover ? LANDCOVER[this.landcover[i]] || LANDCOVER_UNKNOWN : null
            rateSum += kind ? kind.rate : this.settings.infiltration
            storageSum += kind ? kind.storage : 50
          }
        }
        rate[r * simCols + c] = rateSum / (factor * factor)
        storage[r * simCols + c] = storageSum / (factor * factor)
      }
    }
    return { rate, storage }
  }

  // L'état du sol au départ change la réserve : la pluie repart de zéro.
  setSoilState(soilState) {
    this.set({ soilState })
    this.restartRain()
  }

  // Averse type (intensité constante) ou pluie réelle (heure par heure) : la
  // grille de simulation change, la pluie repart de zéro.
  async setRainSource(rainSource) {
    this.set({ rainSource })
    if (rainSource === 'real' && !this.realRain) await this.loadRealRain()
    this.restartRain()
  }

  restartRain() {
    if (this.simulation) this.buildSimulations()
    else this.publishRain()
    this.scene?.clearWater()
  }

  // La pluie mesurée : à partir d'un jour, sur 1, 3 ou 7 jours.
  async setRealRain(patch) {
    this.set(patch)
    await this.loadRealRain()
    this.restartRain()
  }

  // La pluie heure par heure d'Open-Meteo (gratuit, sans clé) : l'archive
  // (réanalyse ERA5) au-delà d'une semaine, les prévisions récentes sinon.
  async loadRealRain() {
    const { realDate: start, realDays: days } = this.settings
    if (!start) return
    const end = new Date(`${start}T12:00:00`)
    end.setDate(end.getDate() + days - 1)
    const endDate = end.toISOString().slice(0, 10)
    const recent = (Date.now() - new Date(`${start}T00:00:00`).valueOf()) / 86400000 < 7
    const host = recent ? 'https://api.open-meteo.com/v1/forecast' : 'https://archive-api.open-meteo.com/v1/archive'
    const url = `${host}?latitude=${SITE.lat}&longitude=${SITE.lng}&start_date=${start}&end_date=${endDate}&hourly=precipitation&timezone=Europe%2FBrussels`
    // Deux choix coup sur coup : seule la dernière demande compte.
    const request = this.rainRequest = Symbol('pluie')
    let status
    this.setRealState({ status: 'Chargement de la pluie mesurée…' })
    try {
      const response = await fetch(url)
      const json = await response.json()
      if (!response.ok) throw new Error(json.reason || response.status)
      if (this.rainRequest !== request) return
      const series = json.hourly.precipitation.map((v) => v || 0)
      this.realRain = { series, start: json.hourly.time[0], total: series.reduce((a, b) => a + b, 0) }
      status = `${formatNumber(this.realRain.total, 1)} mm en ${series.length} h, au plus ${formatNumber(Math.max(...series), 1)} mm/h.`
    } catch (error) {
      if (this.rainRequest !== request) return
      this.realRain = { series: [], start: null, total: 0 }
      status = `Pluie indisponible : ${error.message}`
    }
    this.setRealState({ status, series: this.realRain.series, cursor: 0 })
  }

  setRealState(patch) {
    this.setPart('rain', { real: { ...this.state.rain.real, ...patch } })
  }

  // La part du domaine dont le sol est plein : là, la pluie ruisselle.
  saturatedShare(sim) {
    const storage = sim.options.storageMap
    if (!storage) return null
    this.domainWater(sim)
    let full = 0
    for (const i of this.domainCells) if (sim.soil[i] * 1000 >= storage[i] * 0.98) full++
    return this.domainCells.length ? full / this.domainCells.length : 0
  }

  togglePlay() {
    if (!this.scene) return
    if (!this.simulation) this.buildSimulations()
    this.setPart('rain', { playing: !this.state.rain.playing })
  }

  resetRain() {
    this.simulation?.reset()
    this.baseline?.reset()
    this.scene?.clearWater()
    this.setPart('rain', { playing: false })
    this.publishRain()
  }

  // Appelé à chaque image par la scène : autant de pas que le budget en permet,
  // plafonné par la vitesse choisie.
  tick() {
    this.tickNiva()
    const sim = this.simulation
    if (!sim || !this.state.rain.playing) return
    const start = performance.now()
    const steps = this.settings.speed * 2
    for (let s = 0; s < steps; s++) {
      sim.step(this.simDt)
      this.baseline?.step(this.simDt)
      if (performance.now() - start > FRAME_BUDGET_MS) break
    }
    this.scene.updateWater(sim)
    this.scene.updateParticles(sim)
    const now = performance.now()
    if (!this.lastStats || now - this.lastStats > 250) {
      this.lastStats = now
      this.publishRain()
    }
  }

  publishRain() {
    const sim = this.simulation
    const { settings, realRain } = this
    const real = settings.rainSource === 'real'
    if (!sim || sim.time === 0) {
      this.setPart('rain', {
        time: 0,
        summary: real
          ? `Pluie mesurée : ${formatNumber(realRain?.total || 0)} mm en ${realRain?.series.length || 0} h`
          : `${settings.intensity} mm/h pendant ${formatMinutes(settings.duration)}`,
        stats: [],
        comparison: null,
        real: { ...this.state.rain.real, cursor: 0 },
      })
      return this.publishDesigns()
    }
    let summary = sim.raining ? `Il pleut : ${settings.intensity} mm/h` : 'La pluie a cessé, l\'eau s\'écoule'
    if (real && realRain?.start) {
      const at = new Date(new Date(realRain.start).valueOf() + sim.time * 1000)
      const fallen = realRain.series.slice(0, Math.floor(sim.time / 3600)).reduce((a, b) => a + b, 0)
      const day = at.toLocaleDateString('fr-BE', { weekday: 'long', day: 'numeric', month: 'long' })
      summary = sim.raining
        ? `${day}, ${formatHour(at.getHours() * 60 + at.getMinutes())} : ${formatNumber(sim.intensity, 1)} mm/h, ${formatNumber(fallen)} mm tombés`
        : `Fin de la pluie mesurée (${formatNumber(realRain.total)} mm) : l'eau s'écoule`
    }
    let deepest = 0
    for (const d of sim.depth) if (d > deepest) deepest = d
    const saturated = this.saturatedShare(sim)
    const stats = [
      { label: 'Pluie tombée', value: formatVolume(sim.rained) },
      { label: 'Bue par le sol', value: formatVolume(sim.infiltrated) },
      { label: 'Partie hors de la zone', value: formatVolume(sim.outflow) },
      { label: 'Encore sur le terrain', value: formatVolume(sim.stored()) },
      { label: 'Lame d\'eau la plus profonde', value: formatDepth(deepest) },
    ]
    if (saturated != null) stats.push({ label: 'Sol plein sur le domaine', value: `${formatNumber(saturated * 100)} %` })
    this.setPart('rain', {
      time: sim.time, summary, stats, comparison: this.comparison(),
      real: { ...this.state.rain.real, cursor: real ? sim.time / 3600 : 0 },
    })
    this.publishDesigns()
  }

  // Les aménagements face au terrain actuel : la même pluie tombe sur les deux
  // reliefs en parallèle, on compare ce qui part, ce qui est bu, ce qui reste.
  comparison() {
    const sim = this.simulation
    const base = this.baseline
    if (!sim || !base || !this.activeDesigns.length) return null
    const held = this.designs.reduce((sum, design) => sum + this.designWater(design), 0)
    const kept = this.domainWater(sim)
    const keptBefore = this.domainWater(base)
    const gain = kept - keptBefore
    const percent = keptBefore > 1 ? Math.round((gain / keptBefore) * 100) : 0
    const signed = (volume) => `${volume < 0 ? '−' : '+'}${formatVolume(Math.abs(volume))}`
    return [
      { label: 'Eau retenue dans les ouvrages', value: formatVolume(held) },
      { label: 'Eau gardée sur le domaine', value: `${signed(gain)} (${percent > 0 ? '+' : ''}${percent} %)` },
      { label: 'Bue par le sol en plus', value: signed(sim.infiltrated - base.infiltrated) },
    ]
  }

  // L'eau présente sur l'emprise du domaine (le fond de carte), sans la marge
  // de 150 m autour.
  domainWater(sim) {
    if (!this.domainCells) {
      const bounds = this.options.domain || {}
      if (bounds.west == null) return sim.stored()
      const sw = this.toGrid([bounds.west, bounds.south])
      const ne = this.toGrid([bounds.east, bounds.north])
      const size = sim.cellSize
      const c0 = Math.max(0, Math.floor(sw.x / size))
      const c1 = Math.min(sim.cols - 1, Math.ceil(ne.x / size))
      const r0 = Math.max(0, Math.floor(ne.y / size))
      const r1 = Math.min(sim.rows - 1, Math.ceil(sw.y / size))
      const cells = []
      for (let r = r0; r <= r1; r++) for (let c = c0; c <= c1; c++) cells.push(r * sim.cols + c)
      this.domainCells = cells
    }
    let volume = 0
    for (const i of this.domainCells) volume += sim.depth[i]
    return volume * sim.cellSize * sim.cellSize
  }

  // ---- Surimpressions -------------------------------------------------------

  // Axes d'écoulement et cuvettes à la résolution du MNT (1 px = 1 m), puis les
  // objets de la carte en vectoriel par-dessus, à 2 px par mètre.
  drawOverlay() {
    if (!this.scene || !this.drainage) return
    const { cols, rows } = this.full
    const canvas = this.scene.overlayCanvas
    const context = canvas.getContext('2d')
    context.clearRect(0, 0, canvas.width, canvas.height)

    const raster = document.createElement('canvas')
    raster.width = cols
    raster.height = rows
    const image = raster.getContext('2d').createImageData(cols, rows)
    const data = image.data
    const { accumulation, depression } = this.drainage
    let accMax = AXIS_THRESHOLD
    for (const a of accumulation) if (a > accMax) accMax = a
    const logMin = Math.log10(AXIS_THRESHOLD)
    const logSpan = Math.max(0.1, Math.log10(accMax) - logMin)
    for (let i = 0; i < accumulation.length; i++) {
      const o = i * 4
      if (this.settings.axes && accumulation[i] >= AXIS_THRESHOLD) {
        const t = Math.min(1, (Math.log10(accumulation[i]) - logMin) / logSpan)
        data[o] = 125 - 96 * t
        data[o + 1] = 211 - 133 * t
        data[o + 2] = 252 - 36 * t
        data[o + 3] = 170 + 85 * t
      } else if (this.settings.hollows && depression[i] > 0.05) {
        const t = Math.min(1, depression[i] / 1.5)
        data[o] = 14
        data[o + 1] = 165
        data[o + 2] = 233
        data[o + 3] = 70 + 110 * t
      }
    }
    raster.getContext('2d').putImageData(image, 0, 0)
    context.imageSmoothingEnabled = false
    context.drawImage(raster, 0, 0, canvas.width, canvas.height)

    if (this.settings.features) this.drawFeatures(context, canvas)
    this.drawDesigns(context, canvas)
    this.scene.refreshOverlay()
  }

  async loadFeatures() {
    const { layers } = this.options
    const results = await Promise.all(layers.map(async (layer) => {
      try {
        const url = `${this.urls.features}?layer_id=${encodeURIComponent(layer.id)}`
        const response = await fetch(url, { headers: { Accept: 'application/json' }, credentials: 'same-origin' })
        if (!response.ok) return []
        const collection = await response.json()
        return (collection.features || []).map((feature) => ({ feature, layer }))
      } catch {
        return []
      }
    }))
    if (this.disposed) return
    this.features = results.flat()
    this.drawOverlay()
  }

  drawFeatures(context, canvas) {
    const { meta } = this
    const sx = canvas.width / (meta.cols - 1)
    const sy = canvas.height / (meta.rows - 1)
    const project = ([lng, lat]) => {
      const [x, y] = toMercator(lat, lng)
      return [((x - meta.west) / meta.step) * sx, ((meta.north - y) / meta.step) * sy]
    }
    context.lineJoin = 'round'
    context.lineCap = 'round'
    for (const { feature, layer } of this.features) {
      const geometry = feature.geometry
      if (!geometry?.coordinates) continue
      const color = feature.properties?.color || LAYER_COLORS[layer.kind] || '#fafaf9'
      context.strokeStyle = color
      context.fillStyle = color
      const polygons = geometry.type === 'Polygon' ? [geometry.coordinates]
        : geometry.type === 'MultiPolygon' ? geometry.coordinates : []
      for (const polygon of polygons) {
        context.beginPath()
        for (const ring of polygon) {
          ring.forEach((point, k) => {
            const [px, py] = project(point)
            if (k === 0) context.moveTo(px, py)
            else context.lineTo(px, py)
          })
          context.closePath()
        }
        context.globalAlpha = 0.14
        context.fill('evenodd')
        context.globalAlpha = 0.95
        context.lineWidth = 2.5
        context.stroke()
      }
      const lines = geometry.type === 'LineString' ? [geometry.coordinates]
        : geometry.type === 'MultiLineString' ? geometry.coordinates : []
      for (const line of lines) {
        context.beginPath()
        line.forEach((point, k) => {
          const [px, py] = project(point)
          if (k === 0) context.moveTo(px, py)
          else context.lineTo(px, py)
        })
        context.globalAlpha = 0.95
        context.lineWidth = 2.5
        context.stroke()
      }
      if (geometry.type === 'Point') {
        const [px, py] = project(geometry.coordinates)
        context.globalAlpha = 0.95
        context.beginPath()
        context.arc(px, py, 3, 0, Math.PI * 2)
        context.fill()
      }
    }
    context.globalAlpha = 1
  }

  hypsometryCanvas() {
    const { heights, cols, rows } = this.full
    const [zMin, zMax] = this.zRange
    const canvas = document.createElement('canvas')
    canvas.width = cols
    canvas.height = rows
    const context = canvas.getContext('2d')
    const image = context.createImageData(cols, rows)
    const span = Math.max(1, zMax - zMin)
    for (let i = 0; i < heights.length; i++) {
      const [r, g, b] = ramp((heights[i] - zMin) / span, HYPSOMETRY)
      image.data[i * 4] = r
      image.data[i * 4 + 1] = g
      image.data[i * 4 + 2] = b
      image.data[i * 4 + 3] = 255
    }
    context.putImageData(image, 0, 0)
    return canvas
  }

  // ---- La Niva : la voiture du domaine, aux flèches ----------------------------
  //
  // On la prend, on clique où la poser, on la conduit. Elle roule sur le relief
  // vrai (pente, dévers, bâtiments, eau, sous-bois) et la scène la pose sur le
  // relief exagéré qu'on voit. La nuit, ses phares et sa rampe éclairent le
  // terrain.

  toggleNiva() {
    if (!this.scene) return
    const { active, placing } = this.state.niva
    if (active || placing) return this.parkNiva()
    if (this.state.tool) this.chooseTool(this.state.tool)
    this.bindNivaKeys()
    this.setPart('niva', { placing: true })
  }

  placeNiva(event) {
    const hit = this.scene.pick(event)
    if (!hit) return
    const cell = this.meta.cellSizeM * this.meshFactor
    // Elle regarde là où regarde la caméra.
    const camera = this.scene.camera.position
    const target = this.scene.controls.target
    const heading = Math.atan2(target.x - camera.x, -(target.z - camera.z))
    this.niva = this.nivaApi.createNivaState(hit.col * cell, hit.row * cell, heading)
    this.lastNivaTick = null
    this.scene.showNiva(true)
    const { low, bar, night, active } = this.state.niva
    this.setPart('niva', { placing: false, active: true, camera: this.scene.cameraMode })
    // La nuit, elle arrive phares allumés.
    this.setNivaLights({ low: low || (night && !active), bar })
  }

  parkNiva() {
    this.niva = null
    this.scene.showNiva(false)
    this.resetNivaInput()
    this.setPart('niva', { placing: false, active: false, hud: null })
  }

  // Reposer la Niva ailleurs, sans la ranger.
  moveNiva() {
    this.setPart('niva', { placing: true })
  }

  setNight(night) {
    if (!this.scene) return
    this.scene.setNight(night)
    this.setPart('niva', { night })
    // La nuit, les phares s'allument d'office.
    if (night && this.niva) this.setNivaLights({ low: true })
  }

  setNivaLights(patch) {
    this.setPart('niva', patch)
    const { low, bar } = this.state.niva
    this.scene.setNivaLights({ low, bar })
  }

  toggleNivaLight(which) {
    this.setNivaLights({ [which]: !this.state.niva[which] })
  }

  setNivaCamera(mode) {
    this.scene.setCameraMode(mode)
    this.setPart('niva', { camera: this.scene.cameraMode })
  }

  // Le pavé tactile : maintenir une flèche, comme une touche.
  steerNiva(key, down) {
    this.nivaInput[key] = down
  }

  resetNivaInput() {
    this.nivaInput = { up: false, down: false, left: false, right: false, brake: false }
  }

  bindNivaKeys() {
    if (this.onNivaKey) return
    this.resetNivaInput()
    const keys = {
      ArrowUp: 'up', KeyW: 'up', ArrowDown: 'down', KeyS: 'down',
      ArrowLeft: 'left', KeyA: 'left', ArrowRight: 'right', KeyD: 'right', Space: 'brake',
    }
    this.onNivaKey = (event) => {
      const { placing } = this.state.niva
      if (!this.niva && !placing) return
      if (event.target.closest?.('input, textarea, select, [contenteditable]')) return
      const down = event.type === 'keydown'
      if (down && event.code === 'Escape' && placing) {
        if (this.niva) this.setPart('niva', { placing: false })
        else this.parkNiva()
        return
      }
      if (!this.niva) return
      const key = keys[event.code]
      if (key) {
        event.preventDefault()
        this.nivaInput[key] = down
        return
      }
      if (!down || event.repeat || event.metaKey || event.ctrlKey || event.altKey) return
      if (event.code === 'KeyH') this.toggleNivaLight('low')
      else if (event.code === 'KeyL') this.toggleNivaLight('bar')
      else if (event.code === 'KeyN') this.setNight(!this.state.niva.night)
      else if (event.code === 'KeyC') this.setNivaCamera(this.scene.cameraMode === 'chase' ? 'orbit' : 'chase')
    }
    // Une fenêtre qui perd le focus ne doit pas laisser l'accélérateur enfoncé.
    this.onNivaBlur = () => this.resetNivaInput()
    window.addEventListener('keydown', this.onNivaKey)
    window.addEventListener('keyup', this.onNivaKey)
    window.addEventListener('blur', this.onNivaBlur)
  }

  unbindNivaKeys() {
    if (!this.onNivaKey) return
    window.removeEventListener('keydown', this.onNivaKey)
    window.removeEventListener('keyup', this.onNivaKey)
    window.removeEventListener('blur', this.onNivaBlur)
    this.onNivaKey = null
  }

  tickNiva() {
    if (!this.niva || this.state.niva.placing) return
    const now = performance.now()
    const dt = this.lastNivaTick ? (now - this.lastNivaTick) / 1000 : 0
    this.lastNivaTick = now
    const keys = this.nivaInput
    const input = {
      throttle: (keys.up ? 1 : 0) - (keys.down ? 1 : 0),
      steer: (keys.right ? 1 : 0) - (keys.left ? 1 : 0),
      brake: keys.brake,
    }
    this.nivaApi.stepNiva(this.niva, input, this.nivaTerrain(), dt)
    this.scene.updateNiva(this.niva, dt)
    if (!this.lastNivaHud || now - this.lastNivaHud > 120) {
      this.lastNivaHud = now
      this.publishNivaHud()
    }
  }

  // Le relief que la Niva lit : le terrain nu à 1 m, creusé des aménagements
  // actifs, l'occupation du sol et la hauteur de ce qui dépasse (arbres, toits).
  nivaTerrain() {
    const ground = this.ground || this.full.heights
    if (this.nivaTerrainCache?.ground === ground) return this.nivaTerrainCache
    const { cols, rows, heights: original } = this.full
    const cell = this.meta.cellSizeM
    const { surface, landcover } = this
    this.nivaTerrainCache = {
      ground,
      width: (cols - 1) * cell,
      depth: (rows - 1) * cell,
      height(x, z) {
        const fx = Math.min(cols - 1.001, Math.max(0, x / cell))
        const fz = Math.min(rows - 1.001, Math.max(0, z / cell))
        const c = Math.floor(fx)
        const r = Math.floor(fz)
        const tx = fx - c
        const tz = fz - r
        const i = r * cols + c
        const north = ground[i] * (1 - tx) + ground[i + 1] * tx
        const south = ground[i + cols] * (1 - tx) + ground[i + cols + 1] * tx
        return north * (1 - tz) + south * tz
      },
      cell(x, z) {
        const c = Math.round(x / cell)
        const r = Math.round(z / cell)
        if (c < 0 || r < 0 || c >= cols || r >= rows) return null
        const i = r * cols + c
        return {
          landcover: landcover ? landcover[i] : null,
          above: surface ? surface[i] - original[i] : 0,
          dug: original[i] - ground[i],
        }
      },
    }
    return this.nivaTerrainCache
  }

  publishNivaHud() {
    const state = this.niva
    const pitch = Math.round(state.pitch * 100)
    const message = state.status || state.warning
    this.setPart('niva', {
      hud: {
        speed: formatNumber(Math.abs(state.speed) * 3.6),
        info: `Pente ${pitch > 0 ? '+' : ''}${pitch} % · dévers ${Math.round(Math.abs(state.roll) * 100)} % · ${formatNumber(state.ground)} m`,
        message: message || null,
        stuck: Boolean(state.status),
      },
    })
  }

  // ---- La sonde : ce qu'on sait du point touché ------------------------------

  bindPicking() {
    const element = this.scene.renderer.domElement
    element.addEventListener('pointerdown', (event) => { this.pointerStart = [event.clientX, event.clientY] })
    element.addEventListener('pointerup', (event) => {
      const start = this.pointerStart
      if (!start || Math.hypot(event.clientX - start[0], event.clientY - start[1]) > 5) return
      if (this.state.niva.placing) this.placeNiva(event)
      else if (this.state.tool) this.placeDesign(event)
      else this.probe(event)
    })
  }

  async probe(event) {
    // Une plante sous le clic passe avant le terrain.
    const plantIndex = this.scene.pickPlant(event)
    if (plantIndex != null && this.plantProbe(plantIndex)) return
    const hit = this.scene.pick(event)
    if (!hit) return this.setState({ probe: null })
    await this.ensureStation()
    const col = Math.min(this.full.cols - 1, hit.col * this.meshFactor)
    const row = Math.min(this.full.rows - 1, hit.row * this.meshFactor)
    const i = row * this.full.cols + col
    const lines = []
    if (this.station) {
      const { slope, aspect, wetness, frost } = this.station
      const percent = Math.tan(slope[i]) * 100
      const facing = percent < 2 ? 'à plat' : `pente ${formatNumber(percent)} % tournée ${towards(aspect[i])}`
      lines.push(`Station : ${facing} · sol ${wetnessClass(wetness[i])} · gel ${frostClass(frost[i])} (indices)`)
    }
    if (this.landcover) {
      const kind = LANDCOVER[this.landcover[i]] || LANDCOVER_UNKNOWN
      lines.push(`Occupation : ${kind.label}, boit ~${kind.rate} mm/h, réserve ~${kind.storage} mm`)
    }
    const above = this.surface ? this.surface[i] - this.full.heights[i] : 0
    if (above > 0.5) lines.push(`Arbre, haie ou toit : ${formatNumber(above, 1)} m au-dessus du sol`)
    if (this.settings.sunMode === 'hours' && this.dayHours) {
      lines.push(`Soleil direct : ${formatHours(this.dayHours.hours[i])} sur ${formatHours(this.dayHours.daylight)} de jour`)
    } else if (this.settings.sunMode === 'instant' && this.lastMask) {
      lines.push(`À ${formatHour(this.settings.sunHour)} : ${this.lastMask[i] ? 'au soleil' : 'à l\'ombre'}`)
    }
    // L'écoulement réparti dit ce qui arrive vraiment sur une pente ; l'axe
    // unique ne compte que la maille elle-même hors des talwegs.
    const drained = this.station?.spread[i] || this.drainage?.accumulation[i] || 0
    lines.push(`Surface drainée en amont : ${formatArea(drained)}`)
    const hollow = this.drainage?.depression[i] || 0
    if (hollow > 0.05) lines.push(`Dans une cuvette : l'eau peut y monter de ${formatDepth(hollow)}`)
    const sim = this.simulation
    if (sim && sim.time > 0) {
      const sc = Math.min(sim.cols - 1, Math.floor(col / this.simFactor))
      const sr = Math.min(sim.rows - 1, Math.floor(row / this.simFactor))
      const k = sr * sim.cols + sc
      const speed = Math.hypot(sim.velX[k], sim.velY[k])
      lines.push(`Eau : ${formatDepth(sim.depth[k])}${speed > 0.01 ? `, ${formatNumber(speed, 2)} m/s` : ''}`)
    }
    this.setState({ probe: { title: `Altitude ${formatNumber(this.ground[i], 1)} m`, lines, plantId: null } })
  }

  closeProbe() {
    this.setState({ probe: null })
  }

  setLoading(loading) {
    this.setState({ loading })
  }
}

function csrfToken() {
  return document.querySelector('meta[name="csrf-token"]')?.content || ''
}

function polygonCenter(geometry) {
  const ring = geometry?.coordinates?.[0]
  if (!ring?.length) return null
  const points = ring.slice(0, -1)
  return [points.reduce((s, p) => s + p[0], 0) / points.length, points.reduce((s, p) => s + p[1], 0) / points.length]
}

function heightFromGrid(heights, cols, rows, cell, { x, y }) {
  const c = Math.min(cols - 1, Math.max(0, Math.round(x / cell)))
  const r = Math.min(rows - 1, Math.max(0, Math.round(y / cell)))
  return heights[r * cols + c]
}

function nextPaint() {
  return new Promise((resolve) => setTimeout(resolve, 30))
}

function toMercator(lat, lng) {
  const radius = 6378137
  return [radius * (lng * Math.PI) / 180, radius * Math.log(Math.tan(Math.PI / 4 + (lat * Math.PI) / 360))]
}

function ramp(t, stops) {
  const x = Math.min(1, Math.max(0, t))
  for (let k = 1; k < stops.length; k++) {
    const [t1, c1] = stops[k]
    const [t0, c0] = stops[k - 1]
    if (x <= t1) {
      const f = (x - t0) / (t1 - t0)
      return c0.map((v, j) => Math.round(v + (c1[j] - v) * f))
    }
  }
  return stops[stops.length - 1][1]
}

// L'azimut en mots : « au sud », « à l'ouest »…
function compass(azimuth) {
  const names = ['au nord', 'au nord-est', 'à l\'est', 'au sud-est', 'au sud', 'au sud-ouest', 'à l\'ouest', 'au nord-ouest']
  return names[Math.round(azimuth / (Math.PI / 4)) % 8]
}
