// Un projet : ses groupes d'actions en listes à cocher, sa discussion, et à côté
// où il en est et qui s'y active.
// Rendu par `ProjectsController#show` (`Projects::PageProps`).
import { Head } from '@inertiajs/react'
import { useState } from 'react'

import { CommentThread, type ThreadProps } from '../../components/comments/CommentThread'
import { DueDate, TaskRows } from '../../components/projects/DueDate'
import { BundleDialog, TodoList } from '../../components/projects/TodoList'
import type { Due, Linked, Person, TaskList, TaskRow } from '../../components/projects/types'
import { ActionButton, Avatar, Button, Card, Empty, PageHeader, ProgressBar, RichTextView, Row, Rows, Status, type AvatarPerson, type StatusKind } from '../../components/ui'
import { sendVisit } from '../../utils/visits'

export type Props = {
  project: {
    id: number
    name: string
    status: { kind: StatusKind; label: string }
    due: Due
    carrier: AvatarPerson | null
    team: Linked | null
    descriptionHtml: string | null
  }
  lists: TaskList[]
  totalCount: number
  doneCount: number
  overdueCount: number
  upcoming: TaskRow[]
  teamMembers: { person: AvatarPerson; url: string; carrier: boolean; openCount: number }[]
  people: Person[]
  thread: ThreadProps
  urls: { index: string; show: string; edit: string; tasks: string; bundles: string }
}

export default function Show({ project, lists, totalCount, doneCount, overdueCount, upcoming, teamMembers, people, thread, urls }: Props) {
  const [naming, setNaming] = useState(false)
  return (
    <>
      <Head title={project.name} />
      <PageHeader
        crumbs={[{ label: 'Projets', href: urls.index }, ...(project.team ? [{ label: project.team.name, href: project.team.url }] : []), { label: project.name }]}
        title={project.name}
        tags={
          <>
            <Status {...project.status} />
            <DueDate due={project.due} />
          </>
        }
        phrase={project.carrier && `Porté par ${project.carrier.name}.`}
        intro={!project.team && <a href={urls.edit}>Ce projet n’a pas encore de pôle : choisis-le.</a>}
        actions={
          <>
            <Button icon="pencil" href={urls.edit}>
              Modifier
            </Button>
            <Button variant="primary" icon="plus" onClick={() => setNaming(true)}>
              Nouveau groupe d’actions
            </Button>
          </>
        }
      />
      <div className="ui-split">
        <div className="ui-stack">
          {project.descriptionHtml && (
            <div className="ui-proj-desc">
              <RichTextView html={project.descriptionHtml} />
            </div>
          )}
          {lists.length === 0 && (
            <Empty title="Pas encore d’action">Commence par un groupe d’actions (« Préparer », « Le jour J »…), puis ajoute ce qu’il y a à faire.</Empty>
          )}
          {lists.map((list) => (
            <TodoList key={list.id} list={list} people={people} projectId={project.id} tasksUrl={urls.tasks} />
          ))}
          <CommentThread thread={thread} title="Discussion sur le projet" />
        </div>
        <aside className="ui-stack" aria-label="Où en est le projet">
          <Card title="Où on en est">
            {totalCount === 0 ? (
              <Empty>Rien à mesurer tant qu’il n’y a pas d’action.</Empty>
            ) : (
              <ProgressBar label="Avancement du projet" value={doneCount} max={totalCount} text={`${doneCount} / ${totalCount} ${totalCount > 1 ? 'actions faites' : 'action faite'}`} />
            )}
            {overdueCount > 0 && (
              <p className="ui-late ui-small">{overdueCount > 1 ? `${overdueCount} actions ont passé leur échéance` : '1 action a passé son échéance'}</p>
            )}
            {upcoming.length > 0 && (
              <>
                <h3 className="ui-over ui-proj-sub">Prochaines échéances</h3>
                <TaskRows tasks={upcoming} />
              </>
            )}
          </Card>
          <Card title="Les personnes">
            {teamMembers.length === 0 && <Empty>Personne pour l’instant.</Empty>}
            <Rows>
              {teamMembers.map(({ person, url, carrier, openCount }) => (
                <Row
                  key={url}
                  lead={<Avatar person={person} />}
                  title={person.name}
                  href={url}
                  sub={[[carrier && 'porte le projet', openCount > 0 && `${openCount} action${openCount > 1 ? 's' : ''} à faire`].filter(Boolean).join(' · ') || 'rien à faire pour l’instant']}
                />
              ))}
            </Rows>
          </Card>
          <div>
            <ActionButton
              variant="ghost"
              small
              icon="trash"
              href={urls.show}
              method="delete"
              confirm={{ title: `Supprimer « ${project.name} » ?`, text: 'Le projet et ses actions quittent la liste.', confirmLabel: 'Supprimer le projet', danger: true }}
            >
              Supprimer le projet
            </ActionButton>
          </div>
        </aside>
      </div>
      <BundleDialog open={naming} title="Nouveau groupe d’actions" submitLabel="Créer le groupe" onClose={() => setNaming(false)} send={(name) => sendVisit('post', urls.bundles, { bundle: { name, project_id: project.id } })} />
    </>
  )
}
