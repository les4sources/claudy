// Le contrat entre l'écran React de la carte et son moteur (`map_engine.js`) :
// ce que Rails lui donne (`MapOptions`, `Maps::ShellProps`), l'état qu'il
// publie (`MapState`), et les gestes qu'on peut lui demander.

export type LayerKind =
  | 'network' | 'management' | 'venues' | 'welcome' | 'comments' | 'biodiversity'

export type MapLayer = { id: string; name: string; kind: LayerKind; network: string | null; color: string | null }

export type MapUrls = {
  features: string
  newFeature: string
  occupancy: string
  venue: string
  currentTasks: string
  unifiDevices: string
  search: string
  sketches: string
  sketch: string
  sketchStrokes: string
  venuesTodo: string
  observations: string
  uploads: string
  // Absentes en lecture seule : on ne pose rien sur la carte.
  newComment: string | null
  newObservation: string | null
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
  readOnly: boolean
  layers: MapLayer[]
  urls: MapUrls
}

export type MapTool = 'CircleMarker' | 'Line' | 'Polygon' | 'edit' | 'remove'
export type SketchTool = 'pen' | 'eraser' | 'hand'
export type Sketch = { id: string; name: string; folder: string | null; count: number }

export type Geometry = { type: string; coordinates: unknown[] }
export type MapList = 'observations' | 'venues'

// Ce qu'un geste de la fiche change sur la carte (`MapSheetResponse`).
export type SheetEvent =
  | { type: 'saved'; id: number; layerId: string }
  | { type: 'deleted'; id: number | null; layerId: string }
  | { type: 'comments' }

export type SearchState = {
  query: string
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
  monthFocus: boolean
  hideResolved: boolean
  date: string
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
  toggleMonthFocus(on: boolean): void
  toggleLocate(): void
  shiftDate(days: number): void
  setDate(iso: string): void
  openPanel(url: string): void
  closePanel(): void
  onSheetEvent(event: SheetEvent): void
  loadLayer(id: string): Promise<void>
  focusObservation(id: number): void

  comments: { toggleResolved(on: boolean): void }
  biodiversity: { setFilter(ids: number[] | null): void }
  measure: { toggle(): void; finish(asArea: boolean): void; clearAll(): void }
  search: {
    setQuery(query: string): void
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
