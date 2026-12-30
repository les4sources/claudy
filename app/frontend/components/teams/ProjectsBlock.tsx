// Les projets du pôle (Michael, 2026-10-19) : ceux qui avancent, avec leurs
// tâches, puis ce qu'il y a à faire ensuite. Les terminés restent repliés.
import { DueDate, TaskRows } from '../projects/DueDate'
import { namesOf } from '../projects/words'
import { Button, Card, Disclosure, Empty, ProgressBar, Row, Rows, Status } from '../ui'
import type { OngoingProject, Projects } from './types'

const tasksDone = (done: number, total: number) => `${done} / ${total} ${total > 1 ? 'tâches faites' : 'tâche faite'}`

export function ProjectsBlock({ projects, newUrl }: { projects: Projects; newUrl: string }) {
  const { ongoing, finished, upcoming, shared, summary } = projects
  return (
    <section className="ui-stack" id="projets" aria-labelledby="projets-t">
      <header className="ui-team-h">
        <div>
          <h2 className="ui-h2" id="projets-t">
            Projets
          </h2>
          <p className="ui-muted ui-small">
            {summary ? `${summary}.` : 'Aucun projet pour l’instant.'}
            {shared && ' Ce pôle et ceux qu’il regroupe.'}
          </p>
        </div>
        <Button small icon="plus" href={newUrl}>
          Nouveau projet
        </Button>
      </header>
      <div className="ui-set-split">
        <Card title="En cours" badge={ongoing.length || undefined}>
          {ongoing.length === 0 ? (
            <Empty>Aucun projet en cours.</Empty>
          ) : (
            <Rows>
              {ongoing.map((project) => (
                <ProjectRow key={project.id} project={project} />
              ))}
            </Rows>
          )}
          {finished.length > 0 && (
            <Disclosure summary={finished.length > 1 ? 'Projets terminés' : 'Projet terminé'} count={finished.length}>
              <Rows>
                {finished.map(({ id, name, url, doneCount, totalCount }) => (
                  <Row key={id} title={name} href={url} sub={[totalCount > 0 && tasksDone(doneCount, totalCount)]} />
                ))}
              </Rows>
            </Disclosure>
          )}
        </Card>
        <Card title="Prochaines tâches">
          {upcoming.length === 0 ? <Empty>Rien à faire dans les projets en cours.</Empty> : <TaskRows tasks={upcoming} />}
        </Card>
      </div>
    </section>
  )
}

function ProjectRow({ project }: { project: OngoingProject }) {
  const { name, url, carriers, team, paused, due, doneCount, totalCount, overdueCount } = project
  return (
    <Row
      title={name}
      href={url}
      sub={[[carriers.length > 0 && `Porté par ${namesOf(carriers)}`, team].filter(Boolean).join(', ')]}
      status={
        (paused || due) && (
          <span className="ui-badges">
            {paused && <Status kind="off" label="En pause" />}
            <DueDate due={due} />
          </span>
        )
      }
      aside={
        <div className="ui-team-prog">
          {totalCount === 0 ? (
            <span className="ui-muted ui-small">Pas encore de tâche</span>
          ) : (
            <ProgressBar label="Avancement" value={doneCount} max={totalCount} text={`${tasksDone(doneCount, totalCount)}${overdueCount > 0 ? `, ${overdueCount} en retard` : ''}`} />
          )}
        </div>
      }
    />
  )
}
