import { useState } from 'react'

import { Button, SearchableSelect, TextArea, TextField } from '../../ui'
import { MONTHS } from '../months'
import { useGesture } from './context'
import { Errors, Part, Prose, Remove } from './parts'
import type { Task, TaskList } from './types'

// Le plan de travail d'un objet de Gestion ou d'une plante, mois par mois. Une
// tâche s'ouvre pour être modifiée.
export function Tasks({ tasks, canEdit }: { tasks: TaskList; canEdit: boolean }) {
  // La tâche ouverte ; `'new'` : celle qu'on ajoute.
  const [open, setOpen] = useState<number | 'new' | null>(null)
  return (
    <Part title="Tâches" count={tasks.list.length} aside={<a href={tasks.notebookUrl}>Carnet</a>}>
      {tasks.list.length === 0 && open !== 'new' && <p className="ui-hint">{tasks.empty}</p>}
      <ul className="ui-ms-list">
        {tasks.list.map((task) => (
          <li key={task.id}>
            {open === task.id ? (
              <TaskForm task={task} tasks={tasks} onDone={() => setOpen(null)} />
            ) : (
              <>
                <div className="ui-ms-line">
                  <div>
                    <b>{task.label}</b>
                    <small>{[task.frequency, task.sectorLabel].filter(Boolean).join(' · ')}</small>
                  </div>
                  {canEdit && (
                    <Button small variant="ghost" onClick={() => setOpen(task.id)} aria-label={`Modifier la tâche ${task.label}`}>
                      Modifier
                    </Button>
                  )}
                </div>
                <MonthRow months={task.months} />
                {task.notes && <Prose text={task.notes} />}
              </>
            )}
          </li>
        ))}
      </ul>
      {canEdit &&
        (open === 'new' ? (
          <TaskForm tasks={tasks} onDone={() => setOpen(null)} />
        ) : (
          <Button small icon="plus" onClick={() => setOpen('new')}>
            Ajouter une tâche
          </Button>
        ))}
    </Part>
  )
}

function MonthRow({ months }: { months: number[] }) {
  return (
    <p className="ui-ms-months">
      <span className="ui-sr">{months.map((month) => MONTHS[month - 1]).join(', ')}</span>
      {MONTHS.map((month, index) => (
        <i key={month} aria-hidden="true" title={month} className={months.includes(index + 1) ? 'is-on' : undefined}>
          {month[0].toUpperCase()}
        </i>
      ))}
    </p>
  )
}

function TaskForm({ task, tasks, onDone }: { task?: Task; tasks: TaskList; onDone: () => void }) {
  const [label, setLabel] = useState(task?.label ?? '')
  const [months, setMonths] = useState(task?.months ?? [])
  const [frequency, setFrequency] = useState(task?.frequency ?? '')
  const [sector, setSector] = useState(task?.sector ?? tasks.sector)
  const [notes, setNotes] = useState(task?.notes ?? '')
  const { errors, busy, run } = useGesture()
  const toggle = (month: number) => setMonths(months.includes(month) ? months.filter((other) => other !== month) : [...months, month].sort((a, b) => a - b))

  return (
    <form
      className="ui-ms-box"
      onSubmit={(event) => {
        event.preventDefault()
        void run(task?.url ?? tasks.createUrl, task ? 'patch' : 'post', { map_task: { label, months, frequency, sector, notes } }).then((answer) => answer && onDone())
      }}
    >
      <TextField label="Tâche" required value={label} placeholder="Fauche des orties" onChange={(event) => setLabel(event.target.value)} />
      <fieldset className="ui-field">
        <legend className="ui-label">Mois</legend>
        <div className="ui-ms-months is-edit">
          {MONTHS.map((month, index) => (
            <label key={month} title={month} className={months.includes(index + 1) ? 'is-on' : undefined}>
              <input type="checkbox" className="ui-sr" aria-label={month} checked={months.includes(index + 1)} onChange={() => toggle(index + 1)} />
              {month[0].toUpperCase()}
            </label>
          ))}
        </div>
      </fieldset>
      <div className="ui-ms-2">
        <TextField label="Fréquence" value={frequency} placeholder="tous les 2 ans" onChange={(event) => setFrequency(event.target.value)} />
        <SearchableSelect label="Filière" options={tasks.sectors} value={sector} onChange={setSector} />
      </div>
      <TextArea label="Notes" rows={2} value={notes} onChange={(event) => setNotes(event.target.value)} />
      <Errors errors={errors} />
      <div className="ui-ms-acts">
        <Button small type="submit" variant="primary" loading={busy}>
          {task ? 'Enregistrer la tâche' : 'Ajouter la tâche'}
        </Button>
        <Button small variant="ghost" onClick={onDone}>
          Annuler
        </Button>
        {task && <Remove label="Supprimer" question={`Supprimer la tâche « ${task.label} » ?`} url={task.url} />}
      </div>
    </form>
  )
}
