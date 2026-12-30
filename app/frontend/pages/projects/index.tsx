// Tous les projets : ceux que tu portes, ceux des autres, ceux en pause.
// Rendu par `ProjectsController#index` (`Projects::ListProps`).
import { Head, Link } from '@inertiajs/react'

import type { Due, Person } from '../../components/projects/types'
import { countOf } from '../../components/projects/words'
import { AvatarStack, Button, Disclosure, Empty, PageHeader } from '../../components/ui'

type ProjectRow = {
  id: number
  name: string
  url: string
  team: string | null
  // Où on en est, le dernier point.
  point: string | null
  news: string
  stale: boolean
  freeCount: number
  due: Due
  carriers: Person[]
}

export type Props = { mine: ProjectRow[]; others: ProjectRow[]; paused: ProjectRow[]; done: ProjectRow[]; newUrl: string }

export default function Index({ mine, others, paused, done, newUrl }: Props) {
  const create = (
    <Button variant="primary" icon="plus" href={newUrl}>
      Nouveau projet
    </Button>
  )
  const nothing = mine.length + others.length + paused.length === 0
  return (
    <div className="pj">
      <Head title="Projets" />
      <PageHeader title="Projets" phrase="Ce qu’on veut mettre en place aux 4 Sources." actions={create} />
      {nothing && <Empty title="Aucun projet en cours">Un projet rassemble ses tâches, ses discussions, ses notes et ses documents.</Empty>}
      <Section title="Tu les portes" rows={mine} />
      <Section title={mine.length > 0 ? 'Portés par d’autres' : 'En cours'} rows={others} />
      <Section title="En pause" rows={paused} />
      {done.length > 0 && (
        <div className="pj-sec">
          <Disclosure summary="Terminés" count={done.length}>
            <List rows={done} />
          </Disclosure>
        </div>
      )}
    </div>
  )
}

function Section({ title, rows }: { title: string; rows: ProjectRow[] }) {
  if (rows.length === 0) return null
  return (
    <section className="pj-sec">
      <h2 className="pj-h2">{title}</h2>
      <List rows={rows} />
    </section>
  )
}

const List = ({ rows }: { rows: ProjectRow[] }) => (
  <ul className="pj-list">
    {rows.map(({ id, name, url, team, point, news, stale, freeCount, due, carriers }) => (
      <li key={id}>
        <Link className="pj-row pj-pr" href={url}>
          <span className="pj-row-m">
            <strong className="pj-pr-n">{name}</strong>
            <span>{point ?? 'Pas encore de point sur ce projet.'}</span>
            <span className="pj-pr-s">
              {stale ? <span className="pj-late">{news}</span> : <span>{news}</span>}
              {due && (due.late ? <span className="pj-late">Prévu pour le {due.label}</span> : <span>Pour le {due.label}</span>)}
              {freeCount > 0 && <span>{countOf(freeCount, 'tâche libre', 'tâches libres')}</span>}
              {team && <span>{team}</span>}
            </span>
          </span>
          <AvatarStack people={carriers} small />
        </Link>
      </li>
    ))}
  </ul>
)
