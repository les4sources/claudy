// LE RELIEF du domaine en 3D et la simulation du ruissellement. Rendu par
// `MapReliefsController#show` (`Maps::ReliefProps`). L'écran est dans
// `components/map/relief`, la scène et les calculs dans `utils/map_relief_*.js`.
import { Head } from '@inertiajs/react'

import { ReliefShell } from '../../components/map/relief/ReliefShell'
import type { Props } from '../../components/map/relief/types'
import { Button, Empty } from '../../components/ui'

export default function ReliefPage(props: Props) {
  return (
    <>
      <Head title="Relief 3D" />
      {props.relief ? (
        <ReliefShell options={props.relief} screen={props} />
      ) : (
        <div className="ui-map-none">
          <Empty title="Le relief n’est pas encore installé." action={<Button href={props.mapUrl}>Retour à la carte</Button>}>
            Le modèle de terrain vient du Géoportail de la Wallonie. Il s’installe avec la tâche <code>rake map:terrain:import</code>, en une minute environ.
          </Empty>
        </div>
      )}
    </>
  )
}
