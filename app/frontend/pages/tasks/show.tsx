// La fiche d'une action : à qui, pour quand, ses notes, sa discussion ; à côté,
// le reste de son groupe. Rendu par `TasksController#show` (`Projects::PageProps`).
import { Head } from '@inertiajs/react'

import { CommentThread, type ThreadProps } from '../../components/comments/CommentThread'
import { TaskRows } from '../../components/projects/DueDate'
import { checkTask } from '../../components/projects/TodoList'
import type { Linked, TaskRow } from '../../components/projects/types'
import { ActionButton, Avatar, Button, Card, Check, Empty, Facts, PageHeader, RichTextView, Status, type AvatarPerson, type StatusKind } from '../../components/ui'

export type Props = {
  task: {
    id: number
    name: string
    done: boolean
    open: boolean
    status: { kind: StatusKind; label: string }
    due: string | null
    late: boolean
    humans: { person: AvatarPerson; url: string }[]
    descriptionHtml: string | null
  }
  project: Linked | null
  bundle: string | null
  siblings: TaskRow[]
  thread: ThreadProps
  urls: { projects: string; show: string; edit: string }
}

export default function Show({ task, project, bundle, siblings, thread, urls }: Props) {
  return (
    <>
      <Head title={task.name} />
      <PageHeader
        crumbs={[{ label: 'Projets', href: urls.projects }, ...(project ? [{ label: project.name, href: project.url }] : []), { label: task.name }]}
        title={task.name}
        tags={<Status {...task.status} />}
        actions={
          <Button icon="pencil" href={urls.edit}>
            Modifier
          </Button>
        }
      />
      <div className="ui-split">
        <div className="ui-stack">
          <Card title="L’action">
            <div className="ui-task-check">
              <Check large checked={task.done} label={task.done ? 'Rouvrir l’action' : 'Marquer comme faite'} onToggle={(checked) => checkTask(urls.show, checked)} />
              <b>{task.done ? 'C’est fait' : 'Coche quand c’est fait'}</b>
            </div>
            <Facts
              items={[
                {
                  label: 'Confiée à',
                  value: task.humans.length > 0 && (
                    <span className="ui-who-list">
                      {task.humans.map(({ person, url }) => (
                        <a key={url} className="ui-who" href={url}>
                          <Avatar person={person} small />
                          {person.name}
                        </a>
                      ))}
                    </span>
                  ),
                },
                { label: 'Échéance', value: task.due && task.late ? <Status kind="no" label={`${task.due}, passée`} /> : task.due },
                { label: 'Notes', value: task.descriptionHtml && <RichTextView html={task.descriptionHtml} /> },
              ]}
            />
          </Card>
          <CommentThread thread={thread} title="Discussion sur l’action" />
        </div>
        <aside className="ui-stack" aria-label="Le reste du groupe">
          {bundle && (
            <Card title={`Aussi dans « ${bundle} »`}>
              {siblings.length === 0 ? <Empty>Plus rien d’autre à faire dans ce groupe.</Empty> : <TaskRows tasks={siblings} />}
              {project && (
                <a className="ui-card-link ui-card-foot" href={project.url}>
                  Voir tout le projet
                </a>
              )}
            </Card>
          )}
          <div>
            <ActionButton
              variant="ghost"
              small
              icon="trash"
              href={urls.show}
              method="delete"
              confirm={{ title: `Supprimer « ${task.name} » ?`, text: 'Pour une action abandonnée mais à garder en mémoire, choisis plutôt « Annulée » en la modifiant.', confirmLabel: 'Supprimer l’action', danger: true }}
            >
              Supprimer l’action
            </ActionButton>
          </div>
        </aside>
      </div>
    </>
  )
}
