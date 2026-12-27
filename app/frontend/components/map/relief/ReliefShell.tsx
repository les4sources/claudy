import { useState, type KeyboardEvent } from 'react'

import type { ReliefOptions } from '../../../utils/map_relief_engine'
import { Icon, IconButton } from '../../ui'
import { MapGlyph } from '../shell/glyphs'
import { NivaDash, NivaPane } from './Niva'
import { SunPane } from './SunPane'
import type { Props } from './types'
import { useReliefEngine, type ReliefView } from './useReliefEngine'
import { ViewPane } from './ViewPane'
import { WaterPane } from './WaterPane'

const TABS = [
  { key: 'view', label: 'Vue' },
  { key: 'sun', label: 'Soleil' },
  { key: 'water', label: 'Eau' },
  { key: 'niva', label: 'Niva' },
] as const
type Tab = (typeof TABS)[number]['key']

// Tout l'écran est la scène ; les réglages flottent dessus. Le moteur 3D a son
// élément à lui (`viewport`), React n'y touche jamais.
export function ReliefShell({ options, screen }: { options: ReliefOptions; screen: Props }) {
  const { viewport, state, act } = useReliefEngine(options)
  const view: ReliefView = { state, act }
  const { niva, probe } = state
  return (
    <div className="ui-map ui-rl" data-aim={niva.placing || state.tool !== null || undefined}>
      <div className="ui-map-canvas" ref={viewport} />
      <Panel {...view} screen={screen} />
      {(state.loading || state.failure) && (
        <p className={state.failure ? 'ui-rl-load is-error' : 'ui-rl-load'} role="status">
          {state.failure ?? state.loading}
        </p>
      )}
      <NivaDash {...view} />
      {probe && (
        <aside className="ui-rl-probe" aria-label="Le point touché">
          <header>
            <h2>{probe.title}</h2>
            <IconButton small icon="x" label="Fermer" onClick={() => act((relief) => relief.closeProbe())} />
          </header>
          {probe.lines.map((line) => (
            <p key={line}>{line}</p>
          ))}
          {probe.plantId !== null && <a href={`${screen.mapUrl}?plant=${probe.plantId}`}>Ouvrir la fiche</a>}
        </aside>
      )}
      <p className="ui-rl-keys">
        {niva.active
          ? '↑ ↓ avancer, reculer · ← → tourner · espace freiner · H phares · L rampe · N nuit · C caméra'
          : 'Glisser pour tourner · clic droit pour déplacer · molette pour zoomer · un clic sonde le terrain'}
      </p>
    </div>
  )
}

function Panel({ screen, ...view }: ReliefView & { screen: Props }) {
  const [open, setOpen] = useState(true)
  const [tab, setTab] = useState<Tab>('view')

  function arrows(event: KeyboardEvent<HTMLButtonElement>) {
    const step = { ArrowLeft: -1, ArrowRight: 1 }[event.key]
    if (!step) return
    event.preventDefault()
    const next = TABS[(TABS.findIndex(({ key }) => key === tab) + step + TABS.length) % TABS.length].key
    setTab(next)
    document.getElementById(`relief-tab-${next}`)?.focus()
  }

  return (
    <aside className="ui-map-panel" aria-label="Réglages du relief">
      <button type="button" className="ui-map-head" aria-expanded={open} onClick={() => setOpen(!open)}>
        <MapGlyph name="layers" size={18} />
        <b>Relief 3D</b>
        <Icon name={open ? 'up' : 'down'} size={16} />
      </button>
      <div className="ui-map-body" hidden={!open}>
        <div className="ui-map-tabs ui-rl-tabs" role="tablist" aria-label="Réglages du relief">
          {TABS.map(({ key, label }) => (
            <button
              key={key}
              type="button"
              role="tab"
              id={`relief-tab-${key}`}
              aria-controls="relief-pane"
              aria-selected={tab === key}
              tabIndex={tab === key ? 0 : -1}
              onClick={() => setTab(key)}
              onKeyDown={arrows}
            >
              {label}
            </button>
          ))}
        </div>
        <div className="ui-map-scroll" id="relief-pane" role="tabpanel" aria-labelledby={`relief-tab-${tab}`} key={tab}>
          {tab === 'view' && <ViewPane {...view} />}
          {tab === 'sun' && <SunPane {...view} />}
          {tab === 'water' && <WaterPane {...view} canEdit={screen.canEdit} today={screen.today} />}
          {tab === 'niva' && <NivaPane {...view} />}
          <p className="ui-rl-source">
            Terrain et surface : LiDAR 2021-2022 du SPW, 1 m, sur le domaine et 150 m autour
            {screen.downloadedOn && `, téléchargés le ${screen.downloadedOn}`}. La pluie est une illustration, sans fossés busés.
          </p>
        </div>
        <nav className="ui-map-pages" aria-label="Pages de la carte">
          <a href={screen.mapUrl}>
            <Icon name="left" size={12} />
            Retour à la carte
          </a>
        </nav>
      </div>
    </aside>
  )
}
