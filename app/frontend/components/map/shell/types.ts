import type { MapEngine, MapOptions, MapState } from '../../../utils/map_engine'
import type { SelectOption } from '../../ui'

export type Props = {
  map: MapOptions | null
  baseLayers: { name: string; capturedOn: string | null; href: string; current: boolean }[]
  hasRelief: boolean
  geoportailGroups: { name: string; keys: string[] }[]
  month: string
  plantFilters: { name: string; label: string; options: SelectOption[] }[]
  legend: { label: string; color: string }[]
  frames: { venuesTodo: string; observations: string; bioindicators: string }
  pages: { label: string; href: string; external?: boolean }[]
}

// Ce que chaque morceau de l'écran reçoit : où en est la carte, et comment lui
// demander quelque chose (`act` ne fait rien tant que le moteur n'est pas prêt).
export type MapView = {
  options: MapOptions
  state: MapState
  act: (gesture: (engine: MapEngine) => void) => void
}
