// Le cycle affiché, entre le précédent et le suivant.
import { Link } from '@inertiajs/react'

import { Button, Icon } from '../ui'
import { CycleTags } from './parts'
import type { Cycle } from './types'

type Neighbour = { name: string; url: string } | null

export function CycleNav({ cycle, previous, next, newUrl }: { cycle: Cycle; previous: Neighbour; next: Neighbour; newUrl: string }) {
  const past = cycle.status.kind === 'todo'
  return (
    <nav className="cy-nav" aria-label="Cycle affiché">
      {previous ? (
        <Link className="cy-nav-s" href={previous.url}>
          <Icon name="left" size={18} />
          <span>
            <small>Précédent</small>
            {previous.name}
          </span>
        </Link>
      ) : (
        <span className="cy-nav-s is-off">Aucun cycle avant</span>
      )}
      <div className="cy-nav-c">
        <div>
          <p className="cy-nav-t">{cycle.name}</p>
          <p className="ui-muted ui-small">
            {cycle.dates} ({cycle.duration})
          </p>
          <CycleTags cycle={cycle} />
        </div>
        <div className="ui-row-act">
          <Button small href={cycle.url}>
            Bilan
          </Button>
          {past && cycle.closingUrl && (
            <Button small variant="primary" href={cycle.closingUrl}>
              Clôturer
            </Button>
          )}
        </div>
      </div>
      {next ? (
        <Link className="cy-nav-s is-next" href={next.url}>
          <span>
            <small>Suivant</small>
            {next.name}
          </span>
          <Icon name="right" size={18} />
        </Link>
      ) : (
        <a className="cy-nav-s is-next" href={newUrl}>
          <span>
            <small>Pas de suivant</small>
            Créer un cycle
          </span>
          <Icon name="plus" size={18} />
        </a>
      )}
    </nav>
  )
}
