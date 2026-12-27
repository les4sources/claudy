import { Button, IconButton } from '../../ui'
import { UnplacedList } from './Lists'
import type { MapView } from './types'

// Placer des plantes à la chaîne : on choisit dans le tiroir, on touche la
// carte (ou « Je suis devant »), la suivante est déjà choisie.
export function PlacementDrawer(view: MapView) {
  const { state, act } = view
  return (
    <aside className="ui-map-drawer" aria-label="Placer des plantes" hidden={!state.placement.open}>
      <header>
        <h2>Placer des plantes</h2>
        <Button small icon="plus" title="Une plante qui n’est pas encore dans la liste" onClick={() => act((map) => map.newPlant())}>
          Nouvelle
        </Button>
        <IconButton icon="x" label="Fermer le tiroir" onClick={() => act((map) => map.placement.close())} />
      </header>
      <div className="ui-map-scroll">
        <UnplacedList view={view} />
      </div>
    </aside>
  )
}

export function PlacementBanner({ state, act }: MapView) {
  const { banner, name, mode, hint, warn, confirm, last } = state.placement
  if (!banner) return null
  return (
    <div className="ui-map-banner" role="status">
      <div className="ui-map-banner-h">
        <div>
          {name ? (
            <p>
              {mode === 'move' ? 'Glisse le point, ou touche la carte, pour déplacer ' : 'Touche la carte pour placer '}
              <b>{name}</b>
            </p>
          ) : (
            <p>Plus aucune plante dans cette liste.</p>
          )}
          <p className={warn ? 'ui-hint is-warn' : 'ui-hint'}>{hint}</p>
        </div>
        <IconButton icon="x" label="Annuler (Échap)" onClick={() => act((map) => map.placement.cancel())} />
      </div>
      {name && (
        <div className="ui-map-gestures">
          <Button small onClick={() => act((map) => map.placement.startGps())}>
            {mode === 'move' ? 'Placer ici (GPS)' : 'Je suis devant'}
          </Button>
          {confirm && (
            <Button small variant={confirm.precise ? 'primary' : 'danger'} onClick={() => act((map) => map.placement.confirmGps())}>
              {confirm.label}
            </Button>
          )}
        </div>
      )}
      {last && (
        <div className="ui-map-last">
          <span>{last} : placée.</span>
          <Button small variant="ghost" onClick={() => act((map) => map.placement.adjustLast())}>
            Ajuster
          </Button>
          <Button small variant="ghost" onClick={() => act((map) => map.placement.openLast())}>
            Fiche
          </Button>
          <Button small variant="ghost" onClick={() => act((map) => map.placement.undo())}>
            Annuler
          </Button>
        </div>
      )}
    </div>
  )
}
