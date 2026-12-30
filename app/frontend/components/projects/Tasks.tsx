// Les tâches d'un projet. Une tâche tient sur une ligne ; un clic sur son nom
// ouvre le reste dessous.
import { Link } from '@inertiajs/react'
import { useEffect, useId, useRef, useState } from 'react'

import { sendVisit } from '../../utils/visits'
import { ActionButton, AvatarStack, Button, Check, Confirm, Icon, Menu, RichTextView, Status } from '../ui'
import { NameDialog } from './NameDialog'
import type { Space, Task, TaskFilter, TaskGroup } from './types'
import { useSend } from './useSend'
import { countOf, namesOf } from './words'

export const isFree = (task: Task) => !task.done && task.humans.length === 0

const FILTERS: Record<TaskFilter, { label: string; keep: (task: Task) => boolean }> = {
  open: { label: 'À faire', keep: (task) => !task.done },
  mine: { label: 'À toi', keep: (task) => !task.done && task.mine },
  free: { label: 'Libres', keep: isFree },
  done: { label: 'Faites', keep: (task) => task.done },
}

export function Tasks({ groups, initialFilter, openTask, projectId, bundlesUrl }: { groups: TaskGroup[]; initialFilter: TaskFilter; openTask: number | null; projectId: number; bundlesUrl: Space['urls']['bundles'] }) {
  const all = groups.flatMap((group) => group.tasks)
  const target = all.find(({ id }) => id === openTask)
  // La tâche de l'adresse est faite : on la montre là où elle est.
  const [filter, setFilter] = useState<TaskFilter>(target?.done ? 'done' : initialFilter)
  const [naming, setNaming] = useState(false)
  const shown = groups.filter((group) => filter === 'open' || group.tasks.some(FILTERS[filter].keep))

  return (
    <>
      {all.length > 0 && (
        <div className="pj-chips" role="group" aria-label="Quelles tâches ?">
          {(Object.keys(FILTERS) as TaskFilter[]).map((key) => (
            <button key={key} type="button" className="pj-chip" aria-pressed={filter === key} onClick={() => setFilter(key)}>
              {FILTERS[key].label} <span>{all.filter(FILTERS[key].keep).length}</span>
            </button>
          ))}
        </div>
      )}
      {all.length === 0 && groups.length < 2 ? (
        <p className="pj-none">Aucune tâche. Écris la première en bas de la page.</p>
      ) : (
        shown.map((group) => <Group key={group.id} group={group} filter={filter} openTask={openTask} />)
      )}
      {all.length > 0 && shown.length === 0 && <p className="pj-none">Rien ici pour l’instant.</p>}
      {filter === 'open' && (
        <p className="pj-newgroup">
          <button type="button" className="pj-lnk" onClick={() => setNaming(true)}>
            <Icon name="plus" size={16} />
            Nouveau groupe de tâches
          </button>
        </p>
      )}
      <NameDialog
        open={naming}
        title="Nouveau groupe de tâches"
        submitLabel="Créer le groupe"
        onClose={() => setNaming(false)}
        visit={(name) => ['post', bundlesUrl, { bundle: { name, project_id: projectId } }]}
      />
    </>
  )
}

function Group({ group, filter, openTask }: { group: TaskGroup; filter: TaskFilter; openTask: number | null }) {
  const [folded, setFolded] = useState(false)
  const [renaming, setRenaming] = useState(false)
  const [deleting, setDeleting] = useState(false)
  const { busy, send } = useSend()
  const id = useId()
  const total = group.tasks.length
  const done = group.tasks.filter((task) => task.done).length
  const list = group.tasks.filter(FILTERS[filter].keep)

  return (
    <section className="pj-sec" aria-labelledby={id}>
      <div className="pj-g-h">
        <h2 className="pj-h2" id={id}>
          <button type="button" aria-expanded={!folded} onClick={() => setFolded(!folded)}>
            <Icon name={folded ? 'right' : 'down'} size={18} />
            {group.name}
          </button>
        </h2>
        {total > 0 && (
          <>
            <span className="ui-bar pj-bar" aria-hidden="true">
              <i style={{ width: `${(done / total) * 100}%` }} />
            </span>
            <span className="pj-when">
              {done} sur {total}
              <span className="ui-sr"> {done > 1 ? 'faites' : 'faite'}</span>
            </span>
          </>
        )}
        <Menu
          label={`Gestes sur le groupe « ${group.name} »`}
          items={[
            { label: 'Renommer le groupe', icon: 'pencil', onSelect: () => setRenaming(true) },
            { label: 'Supprimer le groupe', icon: 'trash', danger: true, onSelect: () => setDeleting(true) },
          ]}
        />
      </div>
      {!folded && (
        <ul className="pj-list">
          {list.map((task) => (
            <TaskItem key={task.id} task={task} initiallyOpen={task.id === openTask} />
          ))}
          {list.length === 0 && <li className="pj-pad ui-muted">{total === 0 ? 'Pas encore de tâche dans ce groupe.' : 'Tout est fait.'}</li>}
        </ul>
      )}
      <NameDialog open={renaming} title="Renommer le groupe" initial={group.name} submitLabel="Renommer" onClose={() => setRenaming(false)} visit={(name) => ['patch', group.url, { bundle: { name } }]} />
      <Confirm
        open={deleting}
        title={`Supprimer le groupe « ${group.name} » ?`}
        confirmLabel="Supprimer le groupe"
        danger
        busy={busy}
        onConfirm={async () => {
          await send('delete', group.url)
          setDeleting(false)
        }}
        onCancel={() => setDeleting(false)}
      >
        {total > 0 ? `${countOf(total, 'tâche part', 'tâches partent')} avec lui.` : 'Il est vide.'}
      </Confirm>
    </section>
  )
}

export function TaskItem({ task, initiallyOpen = false }: { task: Task; initiallyOpen?: boolean }) {
  const [open, setOpen] = useState(initiallyOpen)
  const row = useRef<HTMLLIElement>(null)
  const id = useId()
  useEffect(() => {
    if (initiallyOpen) row.current?.scrollIntoView({ block: 'center' })
  }, [initiallyOpen])

  return (
    <li ref={row} className={`pj-task${task.done ? ' is-done' : ''}`}>
      <Check
        checked={task.done}
        label={`${task.done ? 'Rouvrir' : 'Marquer comme faite'} : ${task.name}`}
        onToggle={(checked) => sendVisit('patch', task.url, { task: { status: checked ? 'closed' : 'open' } })}
      />
      <button type="button" className="pj-task-n" aria-expanded={open} aria-controls={open ? id : undefined} onClick={() => setOpen(!open)}>
        {task.name}
      </button>
      {task.inProgress && <Status kind="wait" label="En cours" />}
      {task.due && !task.done && (task.due.late ? <span className="pj-late">En retard, {task.due.label}</span> : <span className="pj-when">{task.due.label}</span>)}
      {task.humans.length > 0 && <AvatarStack people={task.humans} small />}
      {isFree(task) && (
        <TakeButton task={task} />
      )}
      {open && (
        <div className="pj-more" id={id}>
          {task.descriptionHtml ? <RichTextView html={task.descriptionHtml} /> : <p className="ui-muted">Pas encore de précision.</p>}
          <p className="ui-muted">{task.humans.length > 0 ? `Confiée à ${namesOf(task.humans)}.` : task.done ? 'Faite sans avoir été confiée à quelqu’un.' : 'Personne ne s’en occupe encore.'}</p>
          <div className="pj-acts">
            {!task.done && task.mine && (
              <ActionButton small href={task.takeUrl} method="delete">
                Je ne peux plus m’en occuper
              </ActionButton>
            )}
            {!task.done && !task.mine && task.humans.length > 0 && (
              <ActionButton small href={task.takeUrl}>
                Je donne un coup de main
              </ActionButton>
            )}
            <Button small icon="chat" href={task.talkUrl}>
              {task.messagesCount > 0 ? `Voir la discussion (${task.messagesCount})` : 'En discuter'}
            </Button>
            <Button small icon="pencil" href={task.editUrl}>
              Modifier
            </Button>
          </div>
        </div>
      )}
    </li>
  )
}

function TakeButton({ task }: { task: Task }) {
  const { busy, send } = useSend()
  return (
    <button type="button" className="pj-take" aria-label={`Je m’en occupe : ${task.name}`} aria-busy={busy || undefined} onClick={() => void send('post', task.takeUrl)}>
      Je m’en occupe
    </button>
  )
}

// Ce qu'il y a pour la personne qui regarde, la date la plus proche d'abord.
export function ForYou({ groups, freeUrl }: { groups: TaskGroup[]; freeUrl: string }) {
  const all = groups.flatMap((group) => group.tasks)
  const mine = all.filter((task) => !task.done && task.mine).sort((a, b) => (a.sortDate ?? '9999').localeCompare(b.sortDate ?? '9999'))
  const free = all.filter(isFree).length
  if (mine.length === 0 && free === 0) return null
  return (
    <section className="pj-sec" aria-labelledby="pour-toi">
      <h2 className="pj-h2" id="pour-toi">
        Pour toi
      </h2>
      <ul className="pj-list">
        {mine.slice(0, 5).map((task) => (
          <TaskItem key={task.id} task={task} />
        ))}
        {free > 0 && (
          <li>
            <Link className="pj-line" href={freeUrl}>
              <span>
                <strong>{free > 1 ? `${free} tâches cherchent` : '1 tâche cherche'} quelqu’un</strong>
                {mine.length === 0 && ' et tu n’en as aucune ici'}
              </span>
              <Icon name="right" size={18} />
            </Link>
          </li>
        )}
      </ul>
    </section>
  )
}
