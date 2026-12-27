import type { ReactElement } from 'react'

import type { LayerKind, MapTool } from '../../../utils/map_engine'
import { Button, Icon, IconButton } from '../../ui'
import { MapGlyph, type MapGlyphName } from './glyphs'
import { PlantGestures } from './Panel'
import type { MapView, Props } from './types'

// Les outils de dessin, selon la couche : un gîte est une zone, un réseau se
// trace en nœuds et en tracés.
const TOOLS: { tool: MapTool; label: string; glyph: MapGlyphName; kinds: LayerKind[] }[] = [
  { tool: 'CircleMarker', label: 'Point', glyph: 'point', kinds: ['management', 'welcome'] },
  { tool: 'Line', label: 'Ligne (accès)', glyph: 'line', kinds: ['management', 'welcome'] },
  { tool: 'Polygon', label: 'Zone', glyph: 'zone', kinds: ['management', 'venues', 'welcome'] },
  { tool: 'CircleMarker', label: 'Nœud', glyph: 'node', kinds: ['network'] },
  { tool: 'Line', label: 'Tracé', glyph: 'pipe', kinds: ['network'] },
]

export function DrawBar({ state, act }: MapView) {
  const kind = state.activeKind
  if (!state.editable || !kind || state.sketches.activeId) return null
  const button = (tool: MapTool, label: string, picture: ReactElement) => (
    <button
      key={label}
      type="button"
      className="ui-map-tool"
      title={label}
      aria-label={label}
      aria-pressed={state.tool === tool}
      onClick={() => act((map) => map.useTool(tool))}
    >
      {picture}
    </button>
  )
  return (
    <div className="ui-map-bar" role="toolbar" aria-label="Dessiner sur la carte">
      {TOOLS.filter((one) => one.kinds.includes(kind)).map((one) => button(one.tool, one.label, <MapGlyph name={one.glyph} />))}
      <span className="ui-map-sep" />
      {button('edit', 'Déplacer, corriger un tracé', <MapGlyph name="move" />)}
      {button('remove', 'Supprimer', <Icon name="trash" />)}
    </div>
  )
}

// « aujourd'hui », « demain », « il y a 3 jours ».
export function relativeDay(date: string, today: string) {
  const offset = Math.round((Date.parse(date) - Date.parse(today)) / 86_400_000)
  if (offset === 0) return 'aujourd’hui'
  if (offset === 1) return 'demain'
  if (offset === -1) return 'hier'
  return offset > 0 ? `dans ${offset} jours` : `il y a ${-offset} jours`
}

export function dayLabel(date: string) {
  const label = new Date(`${date}T00:00:00Z`).toLocaleDateString('fr-BE', { weekday: 'long', day: 'numeric', month: 'long', timeZone: 'UTC' })
  return label.charAt(0).toUpperCase() + label.slice(1).replace(/ 1 /, ' 1er ')
}

// La carte du jour : qui occupe quoi, un jour à la fois.
export function DayBar({ options, state, act }: MapView) {
  if (state.activeKind !== 'venues') return null
  return (
    <div className="ui-map-day">
      <div className="ui-map-bar">
        <IconButton icon="left" label="Jour précédent" onClick={() => act((map) => map.shiftDate(-1))} />
        <label className="ui-map-date">
          <b>{dayLabel(state.date)}</b>
          <small>{relativeDay(state.date, options.today)}</small>
          <input type="date" aria-label="Choisir le jour" value={state.date} onChange={(event) => event.target.value && act((map) => map.setDate(event.target.value))} />
        </label>
        <IconButton icon="right" label="Jour suivant" onClick={() => act((map) => map.shiftDate(1))} />
        {state.date !== options.today && (
          <Button small onClick={() => act((map) => map.setDate(options.today))}>
            Aujourd’hui
          </Button>
        )}
      </div>
      <Legend
        items={[
          { label: 'Occupé', className: 'is-busy' },
          { label: 'Arrivée ou départ', className: 'is-turn' },
          { label: 'Libre', className: 'is-free' },
        ]}
      />
    </div>
  )
}

function Legend({ items }: { items: { label: string; color?: string; className?: string }[] }) {
  return (
    <ul className="ui-map-legend" aria-label="Légende">
      {items.map((item) => (
        <li key={item.label}>
          <i className={item.className} style={item.color ? { background: item.color } : undefined} />
          {item.label}
        </li>
      ))}
    </ul>
  )
}

// Les mêmes couleurs que sur la page publique des hôtes.
export function WelcomeLegend({ state, legend }: MapView & { legend: Props['legend'] }) {
  if (state.activeKind !== 'welcome') return null
  return (
    <div className="ui-map-day">
      <Legend items={legend} />
    </div>
  )
}

const TOUCH_HINTS: Partial<Record<LayerKind, string>> = {
  comments: 'Touche la carte pour commenter cet endroit',
  biodiversity: 'Touche la carte pour noter une plante ou un animal',
  bioindicators: 'Touche la carte pour photographier des bio-indicatrices',
}

// Sur un téléphone, le panneau est replié : ce que fait un toucher sur la carte
// se dit ici, à portée de pouce.
export function PhoneBar(view: MapView) {
  const { options, state } = view
  const kind = state.activeKind
  if (options.readOnly || !kind || state.placement.open) return null
  if (kind === 'plants') {
    return (
      <div className="ui-map-phone">
        <div className="ui-map-bar">
          <PlantGestures view={view} counted />
        </div>
      </div>
    )
  }
  return TOUCH_HINTS[kind] ? (
    <div className="ui-map-phone">
      <p className="ui-map-say">{TOUCH_HINTS[kind]}</p>
    </div>
  ) : null
}

// La règle et « Ma position », en bas à droite, dans tous les modes.
export function Corner({ state, act }: MapView) {
  const { measure } = state
  return (
    <div className="ui-map-corner">
      <div className="ui-map-corner-r">
        {measure.shown && (
          <div className="ui-map-bar">
            {measure.active && (
              <>
                <Button small variant="ghost" onClick={() => act((map) => map.measure.finish(false))}>
                  Terminer
                </Button>
                <Button small variant="ghost" onClick={() => act((map) => map.measure.finish(true))}>
                  Surface
                </Button>
              </>
            )}
            <Button small variant="ghost" onClick={() => act((map) => map.measure.clearAll())}>
              Effacer
            </Button>
          </div>
        )}
        <button
          type="button"
          className="ui-map-round"
          title="Mesurer une distance ou une surface"
          aria-label="Mesurer une distance ou une surface"
          aria-pressed={measure.active}
          onClick={() => act((map) => map.measure.toggle())}
        >
          <MapGlyph name="ruler" />
        </button>
      </div>
      <button type="button" className="ui-map-round" title="Ma position" aria-label="Ma position" aria-pressed={state.locating} onClick={() => act((map) => map.toggleLocate())}>
        <MapGlyph name="locate" />
      </button>
    </div>
  )
}
