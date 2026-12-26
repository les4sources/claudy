// Un groupe d'actions, façon Basecamp : ce qui reste à cocher, « Ajouter une
// action » sur place, et les actions faites repliées en bas.
import { useForm } from '@inertiajs/react'
import { useState, type CSSProperties, type FormEvent } from 'react'

import { shortName } from '../../utils/short_name'
import { keep, sendVisit } from '../../utils/visits'
import { AvatarStack, Button, Check, DateField, Dialog, Icon, IconButton, SearchableSelect, Status, TextField } from '../ui'
import { DueDate } from './DueDate'
import type { Person, TaskList, Todo } from './types'

export function TodoList({ list, people, projectId, tasksUrl }: { list: TaskList; people: Person[]; projectId: number; tasksUrl: string }) {
  const [adding, setAdding] = useState(false)
  const [renaming, setRenaming] = useState(false)
  const done = list.doneTasks.length
  const total = done + list.openTasks.length
  return (
    <section className="ui-card ui-list" aria-labelledby={`list-${list.id}`}>
      <header className="ui-list-h">
        <h2 className="ui-h2" id={`list-${list.id}`}>
          {list.name}
        </h2>
        {total > 0 && (
          <span className="ui-list-n" aria-label={`${done} sur ${total} faites`}>
            <span className="ui-ring" style={{ '--p': Math.round((done / total) * 100) } as CSSProperties} aria-hidden="true" />
            {done}/{total}
          </span>
        )}
        <IconButton icon="pencil" small label={`Renommer « ${list.name} »`} onClick={() => setRenaming(true)} />
      </header>
      <Todos tasks={list.openTasks} />
      {adding ? (
        <QuickTask list={list} people={people} projectId={projectId} url={tasksUrl} onClose={() => setAdding(false)} />
      ) : (
        <button type="button" className="ui-addtodo" onClick={() => setAdding(true)}>
          <Icon name="plus" size={16} />
          Ajouter une action
        </button>
      )}
      {done > 0 && (
        <details className="ui-done">
          <summary>
            <Icon name="check" size={15} />
            {done} {done > 1 ? 'actions faites' : 'action faite'}
          </summary>
          <Todos tasks={list.doneTasks} />
        </details>
      )}
      <BundleDialog open={renaming} title="Renommer le groupe" initial={list.name} submitLabel="Renommer" onClose={() => setRenaming(false)} send={(name) => sendVisit('patch', list.url, { bundle: { name } })} />
    </section>
  )
}

const Todos = ({ tasks }: { tasks: Todo[] }) => (
  <div className="ui-todos">
    {tasks.map((task) => (
      <TodoItem key={task.id} task={task} />
    ))}
  </div>
)

// Chaque action dit à qui elle est confiée ; à personne, elle propose de
// l'attribuer (Michael, 2026-12-22).
function TodoItem({ task }: { task: Todo }) {
  const { name, done, humans, due } = task
  return (
    <div className={`ui-todo${done ? ' is-done' : ''}`}>
      <Check checked={done} label={done ? `Rouvrir « ${name} »` : `Marquer « ${name} » comme faite`} onToggle={(checked) => checkTask(task.url, checked)} />
      <div className="ui-todo-m">
        <a className="ui-todo-t" href={task.url}>
          {name}
        </a>
        {(!done || humans.length > 0 || due) && (
          <span className="ui-todo-s">
            {task.inProgress && <Status kind="pre" label="En cours" />}
            {humans.length > 0 ? (
              <span className="ui-todo-who">
                <AvatarStack people={humans} small />
                <span aria-hidden="true">{humans.map((human) => human.name).join(', ')}</span>
              </span>
            ) : (
              !done && (
                <a className="ui-todo-who ui-todo-nobody" href={task.editUrl} aria-label={`Attribuer « ${name} »`}>
                  <i aria-hidden="true">
                    <Icon name="plus" size={13} />
                  </i>
                  À attribuer
                </a>
              )
            )}
            <DueDate due={due} />
          </span>
        )}
      </div>
    </div>
  )
}

export const checkTask = (url: string, done: boolean) => sendVisit('patch', url, { task: { status: done ? 'closed' : 'open' } })

// Le nom, à qui, pour quand. Le reste (plusieurs personnes, notes) se règle sur
// la fiche. Le formulaire reste ouvert : on en ajoute souvent plusieurs.
function QuickTask({ list, people, projectId, url, onClose }: { list: TaskList; people: Person[]; projectId: number; url: string; onClose: () => void }) {
  const form = useForm({ name: '', humanId: '', dueDate: '' })
  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (!form.data.name.trim()) return form.setError('name', 'Écris ce qu’il y a à faire.')
    form.transform((data) => ({
      task: { name: data.name, bundle_id: list.id, project_id: projectId, due_date: data.dueDate, human_ids: data.humanId ? [data.humanId] : [] },
    }))
    form.post(url, { ...keep, onSuccess: (page) => page.flash?.alert || form.reset() })
  }
  return (
    <form className="ui-quick" onSubmit={submit} noValidate>
      <TextField label="Qu’y a-t-il à faire ?" autoFocus autoComplete="off" value={form.data.name} error={form.errors.name} onChange={(event) => { form.setData('name', event.target.value); form.clearErrors('name') }} />
      <div className="ui-quick-row">
        <SearchableSelect label="Confiée à" clearable placeholder="Personne pour l’instant" options={people.map((person) => ({ value: person.id, label: shortName(person, people) }))} value={form.data.humanId} onChange={(value) => form.setData('humanId', value)} />
        <DateField label="Échéance" value={form.data.dueDate} onChange={(event) => form.setData('dueDate', event.target.value)} />
      </div>
      <div className="ui-quick-act">
        <Button type="submit" small variant="primary" loading={form.processing}>
          Ajouter l’action
        </Button>
        <Button small onClick={onClose}>
          Fermer
        </Button>
      </div>
    </form>
  )
}

// Nommer un groupe d'actions, nouveau ou pas.
export function BundleDialog({ open, title, initial = '', submitLabel, send, onClose }: { open: boolean; title: string; initial?: string; submitLabel: string; send: (name: string) => Promise<void>; onClose: () => void }) {
  return (
    <Dialog open={open} onClose={onClose} title={title}>
      {open && <BundleForm initial={initial} submitLabel={submitLabel} send={send} onClose={onClose} />}
    </Dialog>
  )
}

function BundleForm({ initial, submitLabel, send, onClose }: { initial: string; submitLabel: string; send: (name: string) => Promise<void>; onClose: () => void }) {
  const [name, setName] = useState(initial)
  const [error, setError] = useState<string>()
  const [busy, setBusy] = useState(false)
  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (!name.trim()) return setError('Donne un nom au groupe.')
    setBusy(true)
    // Refusé, on garde la fenêtre et ce qui est tapé : le message dit pourquoi.
    send(name).then(onClose, () => setBusy(false))
  }
  return (
    <form className="ui-form" onSubmit={submit} noValidate>
      <TextField label="Nom du groupe" placeholder="Par exemple « Préparer le chantier »" autoFocus autoComplete="off" value={name} error={error} onChange={(event) => setName(event.target.value)} />
      <div className="ui-quick-act">
        <Button type="submit" small variant="primary" loading={busy}>
          {submitLabel}
        </Button>
        <Button small onClick={onClose}>
          Annuler
        </Button>
      </div>
    </form>
  )
}
