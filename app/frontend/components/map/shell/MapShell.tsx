import type { MapOptions } from '../../../utils/map_engine'
import { Corner, DayBar, DrawBar, PhoneBar, WelcomeLegend } from './Bars'
import { Frame } from './Frame'
import { Panel } from './Panel'
import { PlacementBanner, PlacementDrawer } from './Placement'
import { SketchBar } from './Sketches'
import type { MapView, Props } from './types'
import { useMapEngine } from './useMapEngine'

// Tout l'écran est la carte ; le reste flotte dessus. Leaflet a son élément à
// lui (`canvas`), React n'y touche jamais.
export function MapShell({ options, screen }: { options: MapOptions; screen: Props }) {
  const { root, canvas, state, act } = useMapEngine(options)
  const view: MapView = { options, state, act }
  return (
    <div className="ui-map" ref={root} data-controller="map">
      <div className="ui-map-canvas" ref={canvas} />
      <Panel {...view} screen={screen} />
      <DrawBar {...view} />
      <SketchBar {...view} />
      <DayBar {...view} />
      <WelcomeLegend {...view} legend={screen.legend} />
      <PhoneBar {...view} />
      <PlacementDrawer {...view} />
      <PlacementBanner {...view} />
      <Corner {...view} />
      <div className="ui-map-sheet" hidden={!state.sheetOpen}>
        <Frame id="feature_panel" />
      </div>
      {state.notice && (
        <p className="ui-map-say is-notice" role="status">
          {state.notice}
        </p>
      )}
    </div>
  )
}
