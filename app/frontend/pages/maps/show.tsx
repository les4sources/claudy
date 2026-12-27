// LA CARTE du domaine. Rendu par `MapsController#show` (`Maps::ShellProps`).
// L'écran est dans `components/map/shell`, Leaflet dans `utils/map_engine.js`.
import { Head } from '@inertiajs/react'

import { MapShell } from '../../components/map/shell/MapShell'
import type { Props } from '../../components/map/shell/types'
import { Empty } from '../../components/ui'

export default function MapPage(props: Props) {
  return (
    <>
      <Head title="Carte" />
      {props.map ? (
        <MapShell options={props.map} screen={props} />
      ) : (
        <div className="ui-map-none">
          <Empty title="Aucun fond de carte n’est installé.">
            Les tuiles s’installent avec la tâche <code>rake map:base_layer:import</code>, qui lit un dossier de tuiles et enregistre la couche.
          </Empty>
        </div>
      )}
    </>
  )
}
