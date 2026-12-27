import { Children, useState, type KeyboardEvent, type ReactNode } from 'react'

import type { MapLayer } from '../../../utils/map_engine'
import { Button, Icon } from '../../ui'
import { MapGlyph } from './glyphs'
import { BioindicatorList, ObservationList, VenuesTodo } from './Lists'
import { Search } from './Search'
import { SketchList } from './Sketches'
import type { MapView, Props } from './types'

const TABS = [
  { key: 'work', label: 'Travailler' },
  { key: 'see', label: 'Afficher' },
] as const
type Tab = (typeof TABS)[number]['key']
const TAB_KEY = 'claudy.map.panel.tab'

function rememberedTab(): Tab {
  try {
    return window.localStorage.getItem(TAB_KEY) === 'see' ? 'see' : 'work'
  } catch {
    return 'work'
  }
}

// Le panneau de la carte (Michael, 2026-10-03). « Travailler » : la couche
// choisie, une seule, et sous elle ce qu'on peut y faire. « Afficher » : le
// fond, le relief, le Géoportail, les filtres. Les pages annexes en pied.
export function Panel({ screen, ...view }: MapView & { screen: Props }) {
  const { options, state, act } = view
  const [tab, setTab] = useState<Tab>(rememberedTab)
  const active = options.layers.find((layer) => layer.id === state.activeLayerId)
  const seen = Number(state.relief) + state.geoportail.length + Number(state.monthFocus)

  function choose(next: Tab) {
    setTab(next)
    try {
      window.localStorage.setItem(TAB_KEY, next)
    } catch {
      // Navigation privée : l'onglet ne se retient pas, rien de plus.
    }
  }

  function arrows(event: KeyboardEvent<HTMLButtonElement>) {
    if (!['ArrowLeft', 'ArrowRight'].includes(event.key)) return
    event.preventDefault()
    const next = tab === 'work' ? 'see' : 'work'
    choose(next)
    document.getElementById(`map-tab-${next}`)?.focus()
  }

  return (
    <aside className="ui-map-panel" aria-label="Panneau de la carte">
      <button type="button" className="ui-map-head" aria-expanded={state.panelOpen} onClick={() => act((map) => map.togglePanel())}>
        {active?.color ? <i className="ui-map-dot" style={{ background: active.color }} /> : <MapGlyph name="layers" size={18} />}
        <b>{active?.name ?? 'La carte seule'}</b>
        <Icon name={state.panelOpen ? 'up' : 'down'} size={16} />
      </button>
      <div className="ui-map-body" hidden={!state.panelOpen}>
        <div className="ui-map-tabs" role="tablist" aria-label="Panneau de la carte">
          {TABS.map(({ key, label }) => (
            <button
              key={key}
              type="button"
              role="tab"
              id={`map-tab-${key}`}
              aria-controls={`map-pane-${key}`}
              aria-selected={tab === key}
              tabIndex={tab === key ? 0 : -1}
              onClick={() => choose(key)}
              onKeyDown={arrows}
            >
              {label}
              {key === 'see' && seen > 0 && <span className="ui-map-n">{seen}</span>}
            </button>
          ))}
        </div>
        <div className="ui-map-scroll">
          <div id="map-pane-work" role="tabpanel" aria-labelledby="map-tab-work" hidden={tab !== 'work'}>
            <Work view={view} screen={screen} />
          </div>
          <div id="map-pane-see" role="tabpanel" aria-labelledby="map-tab-see" hidden={tab !== 'see'}>
            <See view={view} screen={screen} />
          </div>
        </div>
        <nav className="ui-map-pages" aria-label="Pages de la carte">
          {screen.pages.map((page) => (
            <a key={page.label} href={page.href} {...(page.external && { target: '_blank', rel: 'noopener' })}>
              {page.label}
              {page.external && <Icon name="external" size={12} />}
            </a>
          ))}
        </nav>
      </div>
    </aside>
  )
}

function Part({ title, children }: { title: string; children: ReactNode }) {
  return (
    <section className="ui-map-part">
      <h3 className="ui-map-part-t">{title}</h3>
      {children}
    </section>
  )
}

// ── Travailler ──────────────────────────────────────────────────────────────

function Work({ view, screen }: { view: MapView; screen: Props }) {
  const { options, state } = view
  const networks = options.layers.filter((layer) => layer.kind === 'network')
  const others = options.layers.filter((layer) => layer.kind !== 'network')
  const kind = state.activeKind

  return (
    <>
      <Search {...view} plantFilters={screen.plantFilters} />
      <Part title="Réseaux">
        <ul className="ui-map-list">
          {networks.map((layer) => (
            <LayerRow key={layer.id} layer={layer} view={view} />
          ))}
        </ul>
      </Part>
      <Part title="Couches">
        <ul className="ui-map-list">
          {others.map((layer) => (
            <LayerRow key={layer.id} layer={layer} view={view} count={layer.kind === 'plants' ? state.unplaced : 0}>
              {layer.kind === 'plants' && !options.readOnly && <PlantGestures view={view} />}
              {layer.kind === 'comments' && <ResolvedToggle view={view} />}
              {layer.kind === 'venues' && <VenuesTodo view={view} active={kind === 'venues'} />}
              {layer.kind === 'biodiversity' && <ObservationList view={view} active={kind === 'biodiversity'} />}
              {layer.kind === 'bioindicators' && <BioindicatorList view={view} active={kind === 'bioindicators'} />}
            </LayerRow>
          ))}
          <li>
            <button type="button" className="ui-map-pick" aria-pressed={!kind} onClick={() => view.act((map) => map.chooseLayer(null))}>
              <span className="ui-map-pick-t">Aucune, la carte seule</span>
            </button>
          </li>
        </ul>
      </Part>
      <SketchList {...view} />
    </>
  )
}

// Une couche à la fois : la choisir l'affiche seule. Ce qu'on peut y faire se
// range dessous, et ne se voit qu'avec elle.
function LayerRow({ layer, view, count = 0, children }: { layer: MapLayer; view: MapView; count?: number; children?: ReactNode }) {
  const on = view.state.activeLayerId === layer.id
  return (
    <li>
      <button type="button" className="ui-map-pick" aria-pressed={on} onClick={() => view.act((map) => map.chooseLayer(layer.id))}>
        {layer.color && <i className="ui-map-dot" style={{ background: layer.color }} />}
        <span className="ui-map-pick-t">{layer.name}</span>
        {count > 0 && (
          <span className="ui-map-todo" title="Plantes à placer">
            {count}
          </span>
        )}
      </button>
      {Children.toArray(children).length > 0 && (
        <div className="ui-map-extra" hidden={!on}>
          {children}
        </div>
      )}
    </li>
  )
}

// Le nombre à placer se lit déjà sur la ligne de la couche, dans le panneau.
export function PlantGestures({ view: { state, act }, counted = false }: { view: MapView; counted?: boolean }) {
  return (
    <div className="ui-map-gestures">
      <Button small icon="plus" onClick={() => act((map) => map.newPlant())}>
        Nouvelle
      </Button>
      <Button small icon={<MapGlyph name="place" size={16} />} onClick={() => act((map) => map.openPlacement())}>
        {counted && state.unplaced > 0 ? `À placer (${state.unplaced})` : 'À placer'}
      </Button>
    </div>
  )
}

function ResolvedToggle({ view: { state, act } }: { view: MapView }) {
  return <Box label="Masquer les résolus" checked={state.hideResolved} onChange={(on) => act((map) => map.comments.toggleResolved(on))} />
}

function Box({ label, hint, checked, onChange }: { label: string; hint?: string; checked: boolean; onChange: (on: boolean) => void }) {
  return (
    <label className="ui-map-box">
      <input type="checkbox" className="ui-map-check" checked={checked} onChange={(event) => onChange(event.target.checked)} />
      <span>{label}</span>
      {hint && <small>{hint}</small>}
    </label>
  )
}

// ── Afficher ────────────────────────────────────────────────────────────────

function See({ view: { options, state, act }, screen }: { view: MapView; screen: Props }) {
  const layers = new Map(options.geoportail.map((layer) => [layer.key, layer]))
  return (
    <>
      <Part title="Fond de carte">
        <ul className="ui-map-list">
          {screen.baseLayers.map((layer) => (
            <li key={layer.href}>
              <a className="ui-map-pick" href={layer.href} aria-current={layer.current ? 'true' : undefined}>
                <span className="ui-map-pick-t">{layer.name}</span>
                {layer.capturedOn && <span className="ui-map-n">{layer.capturedOn}</span>}
              </a>
            </li>
          ))}
        </ul>
        {screen.hasRelief && <Box label="Relief" checked={state.relief} onChange={(on) => act((map) => map.toggleRelief(on))} />}
      </Part>
      <Part title="Filtre">
        <Box label="À faire ce mois-ci" hint={screen.month} checked={state.monthFocus} onChange={(on) => act((map) => void map.toggleMonthFocus(on))} />
      </Part>
      <Part title="Géoportail de Wallonie">
        <p className="ui-hint">Touche la carte pour lire le détail d’une couche affichée.</p>
        {screen.geoportailGroups.map((group) => {
          const on = group.keys.filter((key) => state.geoportail.includes(key)).length
          return (
            <details key={group.name} className="ui-map-group">
              <summary>
                <Icon name="right" size={14} />
                <span>{group.name}</span>
                <span className={on > 0 ? 'ui-map-n is-on' : 'ui-map-n'}>{`${on} / ${group.keys.length}`}</span>
              </summary>
              {group.keys.map((key) => (
                <Box
                  key={key}
                  label={layers.get(key)?.name ?? key}
                  checked={state.geoportail.includes(key)}
                  onChange={(checked) => act((map) => map.toggleGeoportail(key, checked))}
                />
              ))}
            </details>
          )
        })}
      </Part>
    </>
  )
}
