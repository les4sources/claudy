// Le contrat entre l'écran React du relief et son moteur (`map_relief_engine.js`) :
// ce que Rails lui donne (`ReliefOptions`, `Maps::ReliefProps`), l'état qu'il
// publie (`ReliefState`), et les gestes qu'on peut lui demander.

export type ReliefOptions = {
  meta: {
    cols: number
    rows: number
    west: number
    north: number
    step: number
    cellSizeM: number
    zMin: number
    zUnit: number
    nodata: number
  }
  surfaceMeta: { zMin?: number; zUnit?: number }
  domain: { west: number; south: number; east: number; north: number } | null
  layers: { id: string | number; kind: string }[]
  plantsLayer: string | number | null
  urls: {
    grid: string
    texture: string | null
    surface: string | null
    landcover: string | null
    features: string
    designs: string
  }
}

export type Base = 'ortho' | 'altitudes' | 'canopy' | 'aspect' | 'wetness' | 'frost' | 'landcover' | 'blocks'
export type Overlay = 'axes' | 'hollows' | 'features' | 'particles'
export type SunMode = 'off' | 'instant' | 'hours'
export type SunDate = '12-21' | '03-20' | '06-21' | 'today'
export type SoilState = 'dry' | 'normal' | 'wet'
export type RainSource = 'typical' | 'real'
export type PlantMode = 'off' | 'markers' | 'mature'
export type PlantFilter = 'all' | 'planned' | 'existing'
export type DesignType = 'swale' | 'keyline' | 'pond' | 'hedge'
export type DesignOption = 'width' | 'depth' | 'berm' | 'grade' | 'radius' | 'pondDepth' | 'hedgeWidth' | 'hedgeBerm'
export type RainOption = 'intensity' | 'duration' | 'infiltration' | 'speed'
export type NivaLight = 'low' | 'bar'
export type NivaCamera = 'chase' | 'orbit'
export type NivaKey = 'up' | 'down' | 'left' | 'right' | 'brake'

export type ReliefSettings = Record<Overlay, boolean> &
  Record<DesignOption, number> &
  Record<RainOption, number> & {
    base: Base
    exaggeration: number
    contour: number
    sunMode: SunMode
    sunDate: SunDate
    // En minutes depuis minuit.
    sunHour: number
    solidSurface: boolean
    soilState: SoilState
    rainSource: RainSource
    realDate: string
    realDays: number
    plantMode: PlantMode
    plantFilter: PlantFilter
  }

export type Design = {
  id: number
  name: string
  type: DesignType
  enabled: boolean
  length: number
  width?: number | null
  depth?: number | null
  grade?: number | null
  radius?: number | null
  // Ce qu'il peut retenir, et ce qu'il retient (vide tant qu'il ne pleut pas), en m³.
  capacity: number
  water: number | null
}

export type Reading = { label: string; value: string }

export type RainState = {
  playing: boolean
  // En secondes simulées.
  time: number
  summary: string
  stats: Reading[]
  // Avec les aménagements, par rapport au terrain actuel.
  comparison: Reading[] | null
  // La pluie mesurée, heure par heure (mm) ; `cursor` : l'heure simulée.
  real: { status: string; series: number[]; cursor: number }
}

export type NivaState = {
  placing: boolean
  active: boolean
  low: boolean
  bar: boolean
  camera: NivaCamera
  night: boolean
  hud: { speed: string; info: string; message: string | null; stuck: boolean } | null
}

// Ce qu'on sait du point touché ; `plantId` quand c'est une plante.
export type Probe = { title: string; lines: string[]; plantId: number | null }

export type ReliefState = {
  loading: string | null
  failure: string | null
  hasSurface: boolean
  hasLandcover: boolean
  settings: ReliefSettings
  plants: { total: number; planned: number }
  sun: { status: string; daylight: number | null; playing: boolean }
  tool: DesignType | null
  designHint: string
  designs: Design[]
  rain: RainState
  niva: NivaState
  probe: Probe | null
}

export const DESIGN_COLORS: Record<DesignType, string>
export const SUN_HOURS: { min: number; max: number }
export function initialState(options: ReliefOptions): ReliefState

export class ReliefEngine {
  constructor(viewport: HTMLElement, options: ReliefOptions, onChange: (state: ReliefState) => void)
  state: ReliefState
  start(): Promise<void>
  destroy(): void

  setBase(base: Base): Promise<void>
  setExaggeration(value: number): void
  setContour(interval: number): void
  toggle(key: Overlay, on: boolean): void
  toggleSurface(on: boolean): void
  resetView(): void
  setPlantMode(mode: PlantMode): void
  setPlantFilter(filter: PlantFilter): void

  setSunMode(mode: SunMode): void
  setSunDate(date: SunDate): void
  setSunHour(minutes: number): void
  toggleDay(): void

  chooseTool(tool: DesignType): void
  setDesignOption(key: DesignOption, value: number): void
  highlightDesign(id: number): void
  clearHighlight(): void
  toggleDesign(id: number): Promise<void>
  removeDesign(id: number): Promise<void>

  setRain(key: RainOption, value: number): void
  setSoilState(state: SoilState): void
  setRainSource(source: RainSource): Promise<void>
  setRealRain(patch: { realDate?: string; realDays?: number }): Promise<void>
  togglePlay(): void
  resetRain(): void

  setNight(on: boolean): void
  toggleNiva(): void
  moveNiva(): void
  toggleNivaLight(which: NivaLight): void
  setNivaCamera(mode: NivaCamera): void
  steerNiva(key: NivaKey, down: boolean): void

  closeProbe(): void
}
