// Écran d'exemple React (2026-12-15) : il prouve le branchement complet
// (données Rails → props typées, état local, visite Inertia sans rechargement)
// et sert de modèle pour les nouveaux écrans. Rendu par
// `ReactExampleController#show`. Voir docs/ecrans-react.md.
import { Head, Link, usePage } from '@inertiajs/react'
import { useMemo, useState } from 'react'

import { Card, Empty, PageHeader, Row, Rows, Status, type StatusKind } from '../../components/ui'
import { fold, phraseFor } from './phrase'

export type Arrival = {
  id: number
  name: string
  dates: string
  status: { kind: StatusKind; label: string }
  url: string
}

export type Props = {
  days: number
  dayChoices: number[]
  arrivals: Arrival[]
}

export default function Show({ days, dayChoices, arrivals }: Props) {
  const { currentUser } = usePage().props
  const [query, setQuery] = useState('')

  // Filtre local, sans aller-retour serveur : « sans casse ni accents »,
  // comme les listes cherchables du reste de Claudy.
  const visible = useMemo(() => {
    const needle = fold(query.trim())
    return needle ? arrivals.filter((arrival) => fold(arrival.name).includes(needle)) : arrivals
  }, [arrivals, query])

  return (
    <>
      <Head title="Exemple React" />
      <PageHeader
        over="Nouvelle interface"
        title="Exemple React"
        phrase={
          <>
            {currentUser ? `Salut ${currentUser.firstName}, ` : ''}
            <mark className="ui-hl">{phraseFor(arrivals.length, days)}</mark>. Cet écran est rendu par React.
          </>
        }
        actions={
          <nav className="ui-seg" aria-label="Période">
            {dayChoices.map((choice) => (
              <Link
                key={choice}
                href={`?jours=${choice}`}
                className="ui-seg-i"
                aria-current={choice === days ? 'page' : undefined}
                preserveState
                preserveScroll
              >
                {choice} jours
              </Link>
            ))}
          </nav>
        }
      />

      <div className="ui-stack">
        <Card title="Prochaines arrivées" badge={visible.length}>
          <label className="mb-4 block">
            <span className="ui-sr">Chercher un séjour</span>
            <input
              className="ui-input"
              type="search"
              placeholder="Chercher un nom…"
              value={query}
              onChange={(event) => setQuery(event.target.value)}
            />
          </label>
          {visible.length === 0 ? (
            <Empty>
              <Status kind="ok" label="Rien ici" />
              {query ? 'Aucun séjour ne correspond à ta recherche.' : `Aucune arrivée dans les ${days} prochains jours.`}
            </Empty>
          ) : (
            <Rows>
              {visible.map((arrival) => (
                <Row
                  key={arrival.id}
                  icon="in"
                  title={arrival.name}
                  href={arrival.url}
                  sub={[arrival.dates]}
                  status={<Status kind={arrival.status.kind} label={arrival.status.label} />}
                />
              ))}
            </Rows>
          )}
        </Card>
      </div>
    </>
  )
}
