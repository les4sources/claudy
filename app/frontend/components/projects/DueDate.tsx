import { Icon, Row, Rows, Status } from '../ui'
import type { Due, TaskRow } from './types'

// Une échéance : en rouge et en toutes lettres quand elle est passée.
export function DueDate({ due }: { due: Due }) {
  if (!due) return null
  if (due.late) return <Status kind="no" label={`En retard, ${due.label}`} />
  return (
    <span className="ui-due">
      <Icon name="calendar" size={14} />
      {due.label}
    </span>
  )
}

// Des actions à ouvrir, chacune avec son échéance dessous.
export function TaskRows({ tasks }: { tasks: (TaskRow & { project?: string | null })[] }) {
  return (
    <Rows>
      {tasks.map((task) => (
        <Row key={task.id} title={task.name} href={task.url} sub={[task.project]} status={<DueDate due={task.due} />} />
      ))}
    </Rows>
  )
}
