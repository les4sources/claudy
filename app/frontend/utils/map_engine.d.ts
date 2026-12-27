// Le contrat entre l'écran React de la carte et son moteur (`map_engine.js`) :
// ce que Rails lui donne (`MapOptions`, `Maps::ShellProps`), l'état qu'il
// publie (`MapState`), et les gestes qu'on peut lui demander.

export type LayerKind =
  | 'network' | 'management' | 'venues' | 'welcome' | 'plants' | 'comments' | 'biodiversity' | 'bioindicators'

export type MapLayer = { id: string; name: string; kind: LayerKind; network: string | null; color: string | null }

export type GeoportailLayer = {
  key: string
  name: string
  group: string
  url: string
  layers: string
  opacity: number
  zIndex: number
  maxNativeZoom: number | null
  infoService: string | null
  infoLayers: string | null
}

export type MapUrls = {
  features: string
  newFeature: string
  occupancy: string
  venue: string
  currentTasks: string
  plant: string
  newPlant: string
  unplaced: string
  place: string
  unplace: string
  unifiDevices: string
  search: string
  sketches: string
  sketch: string
  sketchStrokes: string
  venuesTodo: string
  observations: string
  bioindicators: string
  uploads: string
  // Absentes en lecture seule : on ne pose rien sur la carte.
  newComment: string | null
  newObservation: string | null
  newBioindicator: string | null
}

export type MapOptions = {
  tilesUrl: string
  bounds: [number, number][]
  center: [number, number] | []
  minZoom: number
  maxZoom: number
  date: string
  today: string
  focusFeature: number | null
  focusPlant: number | null
  openNewPlant: boolean
  readOnly: boolean
  unplaced: number
  layers: MapLayer[]
  geoportail: GeoportailLayer[]
  urls: MapUrls
}

export type MapTool = 'CircleMarker' | 'Line' | 'Polygon' | 'edit' | 'remove'
export type SketchTool = 'pen' | 'eraser' | 'hand'
export type Sketch = { id: string; name: string; folder: string | null; count: number }

export type Geometry = { type: string; coordinates: unknown[] }
export type MapList = 'observations' | 'bioindicators' | 'venues' | 'unplaced'

// Ce qu'un geste de la fiche change sur la carte (`MapSheetResponse`).
export type SheetEvent =
  | { type: 'saved'; id: number; layerId: string }
  | { type: 'deleted'; id: number | null; layerId: string }
  | { type: 'unplaced'; layerId: string }
  | { type: 'created' }
  | { type: 'comments' }

type PickedPlant = { plantId: number; plantName: string; featureId?: number | null }

export type PlacementState = {
  open: boolean
  banner: boolean
  selectedId: number | null
  name: string | null
  mode: 'place' | 'move' | null
  hint: string
  warn: boolean
  confirm: { label: string; precise: boolean } | null
  last: string | null
}

export type SearchState = {
  query: string
  filters: Record<string, string>
  supported: boolean
  active: boolean
  pending: boolean
  count: number
  index: number
}

export type SketchState = {
  list: Sketch[]
  shown: string[]
  activeId: string | null
  tool: SketchTool
  canUndo: boolean
  status: 'saved' | 'saving' | 'error'
}

export type MapState = {
  activeLayerId: string | null
  activeKind: LayerKind | null
  panelOpen: boolean
  // La fiche ouverte ; `sheetOpen` faux la cache sans la fermer (téléphone).
  sheet: { url: string; nonce: number } | null
  sheetOpen: boolean
  // Le tracé qu'on vient de finir, pas encore enregistré.
  pendingGeometry: Geometry | null
  revisions: Record<MapList, number>
  editable: boolean
  tool: MapTool | null
  notice: string | null
  locating: boolean
  relief: boolean
  geoportail: string[]
  monthFocus: boolean
  hideResolved: boolean
  date: string
  unplaced: number
  placement: PlacementState
  search: SearchState
  measure: { active: boolean; shown: boolean }
  sketches: SketchState
}

export function initialState(options: MapOptions): MapState

export class MapEngine {
  constructor(root: HTMLElement, canvas: HTMLElement, options: MapOptions, onChange: (state: MapState) => void)
  state: MapState
  start(): void
  destroy(): void

  togglePanel(): void
  chooseLayer(id: string | null): void
  useTool(tool: MapTool): void
  toggleRelief(on: boolean): void
  toggleGeoportail(key: string, on: boolean): void
  toggleMonthFocus(on: boolean): void
  toggleLocate(): void
  shiftDate(days: number): void
  setDate(iso: string): void
  newPlant(): void
  openPlacement(): void
  openPanel(url: string): void
  closePanel(): void
  onSheetEvent(event: SheetEvent): void
  loadLayer(id: string): Promise<void>
  pickPlant(plant: PickedPlant): void
  movePlant(plant: PickedPlant): void
  gpsPlacePlant(plant: PickedPlant): void
  placePlantFromPanel(plant: PickedPlant): void
  focusObservation(id: number): void
  focusBioindicator(id: number): void

  comments: { toggleResolved(on: boolean): void }
  biodiversity: { setFilter(ids: number[] | null): void }
  bioindicators: { setFilter(ids: number[] | null): void }
  measure: { toggle(): void; finish(asArea: boolean): void; clearAll(): void }
  placement: {
    setList(plants: { id: number; name: string }[], filters: { zone: string | null; total: number }): void
    close(): void
    cancel(): void
    startGps(): void
    confirmGps(): void
    undo(): void
    openLast(): void
    adjustLast(): void
  }
  search: {
    setQuery(query: string): void
    setFilter(name: string, value: string): void
    clear(): void
    step(delta: number): void
    keydown(event: { key: string; preventDefault(): void }): void
  }
  sketches: {
    setVisible(id: string, visible: boolean): void
    toggleActive(id: string): void
    saveForm(id: string | null, values: { name: string; folder: string }): Promise<string | null>
    remove(id: string): Promise<void>
    setTool(tool: SketchTool): void
    undo(): void
    save(): void
    deactivate(): void
  }
}
