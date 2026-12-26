// Les projets en cartes, rangés par pôle, et à côté les actions de la personne.
// Rendu par `ProjectsController#index` (`Projects::PageProps`).
import { Head } from '@inertiajs/react'

import { DueDate, TaskRows } from '../../components/projects/DueDate'
import type { Due, TaskRow } from '../../components/projects/types'
import { AvatarStack, Button, Card, Empty, PageHeader, ProgressBar, Segmented, Status, type AvatarPerson, type StatusKind } from '../../components/ui'

type ProjectCard = {
  id: number
  url: string
  name: string
  // Rien quand le projet suit son cours.
  status: { kind: StatusKind; label: string } | null
  paused: boolean
  excerpt: string | null
  doneCount: number
  totalCount: number
  overdueCount: number
  people: AvatarPerson[]
  due: Due
}

export type Props = {
  phrase: string
  doneView: boolean
  ongoingCount: number
  doneCount: number
  groups: { id: number | null; name: string | null; url: string | null; projects: ProjectCard[] }[]
  myTasks: (TaskRow & { project: string | null })[]
  urls: { index: string; done: string; new: string }
}

export default function Index({ phrase, doneView, ongoingCount, doneCount, groups, myTasks, urls }: Props) {
  return (
    <>
      <Head title="Projets" />
      <PageHeader
        title="Projets"
        phrase={phrase}
        actions={
          <Button variant="primary" icon="plus" href={urls.new}>
            Nouveau projet
          </Button>
        }
      />
      <Segmented
        label="Quels projets"
        items={[
          { label: 'En cours', count: ongoingCount, href: urls.index, current: !doneView },
          { label: 'Terminés', count: doneCount, href: urls.done, current: doneView },
        ]}
      />
      <div className="ui-split ui-split-mine">
        <div className="ui-stack">
          {groups.length === 0 && (
            <Empty title={doneView ? 'Aucun projet terminé' : 'Aucun projet en cours'}>
              {doneView ? 'Un projet arrive ici quand on le marque « Terminé ».' : 'Un projet appartient à un pôle et rassemble ses actions.'}
            </Empty>
          )}
          {groups.map(({ id, name, url, projects }) => (
            <section key={id ?? 'none'} className="ui-pgroup" aria-labelledby={`pole-${id ?? 'sans'}`}>
              <header className="ui-pgroup-h">
                <h2 className="ui-h2" id={`pole-${id ?? 'sans'}`}>
                  {url ? <a href={url}>{name}</a> : 'Sans pôle'}
                </h2>
                <span className="ui-muted ui-small">
                  {projects.length} projet{projects.length > 1 && 's'}
                </span>
              </header>
              {!url && <p className="ui-muted ui-small">Ouvre chaque projet et choisis son pôle : c’est depuis sa page qu’on le suit.</p>}
              <div className="ui-pgrid">
                {projects.map((project) => (
                  <ProjectTile key={project.id} project={project} />
                ))}
              </div>
            </section>
          ))}
        </div>
        <aside className="ui-stack" aria-label="Tes actions">
          <Card title="Tes actions" badge={myTasks.length || undefined}>
            {myTasks.length === 0 ? <Empty>Rien ne t’est confié dans les projets pour l’instant.</Empty> : <TaskRows tasks={myTasks} />}
          </Card>
        </aside>
      </div>
    </>
  )
}

// Toute la carte mène au projet (lien étiré sur le titre).
function ProjectTile({ project }: { project: ProjectCard }) {
  const { name, url, status, paused, excerpt, doneCount, totalCount, overdueCount, people, due } = project
  return (
    <article className={`ui-pcard${paused ? ' is-paused' : ''}`}>
      <h3 className="ui-pcard-t">
        <a className="ui-pcard-a" href={url}>
          {name}
        </a>
      </h3>
      {excerpt && <p className="ui-pcard-d">{excerpt}</p>}
      {status && (
        <div className="ui-pcard-st">
          <Status {...status} />
        </div>
      )}
      {totalCount === 0 ? (
        <p className="ui-pcard-prog ui-muted ui-small">Pas encore d’action</p>
      ) : (
        <div className="ui-pcard-prog">
          <ProgressBar
            label="Avancement"
            value={doneCount}
            max={totalCount}
            text={`${doneCount} / ${totalCount} ${totalCount > 1 ? 'actions faites' : 'action faite'}${overdueCount > 0 ? `, ${overdueCount} en retard` : ''}`}
          />
        </div>
      )}
      <footer className="ui-pcard-f">
        <AvatarStack people={people} small />
        <DueDate due={due} />
      </footer>
    </article>
  )
}
