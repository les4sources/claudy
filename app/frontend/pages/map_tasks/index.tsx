// CARNET DE GESTION : ce qui revient chaque année sur le domaine, mois par mois.
// Rendu par `MapTasksController#index` (`Maps::NotebookProps`).
import { Head } from '@inertiajs/react'
import { useState } from 'react'

import { MONTHS } from '../../components/map/months'
import { YearStrip } from '../../components/map/YearStrip'
import { Card, Disclosure, Empty, FilterBar, Icon, PageHeader, Row, Rows, Segmented, type Segment } from '../../components/ui'

export type NotebookTask = {
  id: number
  label: string
  detail: string
  months: number[]
  notes: string | null
  subject: { name: string; url: string }
}

export type Props = {
  months: { number: number; name: string; abbr: string; tasks: NotebookTask[] }[]
  undated: NotebookTask[]
  currentMonth: number
  sectors: Segment[]
}

export default function Index({ months, undated, currentMonth, sectors }: Props) {
  const [chosen, setChosen] = useState(currentMonth)
  const month = months[chosen - 1]
  const now = months[currentMonth - 1].tasks.length

  return (
    <>
      <Head title="Carnet de gestion" />
      <PageHeader
        title="Carnet de gestion"
        phrase={now === 0 ? 'Rien à faire ce mois-ci.' : `${now} tâche${now > 1 ? 's' : ''} ce mois-ci.`}
        intro="Ce qui revient chaque année sur le domaine. Une tâche s’ajoute depuis la fiche d’un lieu ou d’une plante, sur la carte."
      />
      <div className="ui-stack">
        <FilterBar>
          <Segmented label="Filière" items={sectors} />
        </FilterBar>
        <YearStrip
          label="Le mois à montrer"
          noun="tâche"
          months={months.map(({ tasks, ...rest }) => ({ ...rest, count: tasks.length }))}
          current={currentMonth}
          chosen={chosen}
          onChoose={setChosen}
        />
        <Card title={month.name} badge={month.tasks.length || undefined}>
          {month.tasks.length === 0 ? <Empty>Aucune tâche ce mois-là.</Empty> : <Tasks tasks={month.tasks} month={chosen} />}
        </Card>
        {undated.length > 0 && (
          <Disclosure summary="Sans mois précis" count={undated.length}>
            <Tasks tasks={undated} />
          </Disclosure>
        )}
      </div>
    </>
  )
}

function Tasks({ tasks, month }: { tasks: NotebookTask[]; month?: number }) {
  return (
    <Rows>
      {tasks.map((task) => {
        const others = task.months.filter((other) => other !== month)
        return (
          <Row
            key={task.id}
            title={task.label}
            sub={[
              <a className="ui-mp-where" href={task.subject.url}>
                <Icon name="map" size={15} />
                {task.subject.name}
              </a>,
              [task.detail, others.length > 0 && `aussi en ${others.map((other) => MONTHS[other - 1]).join(', ')}`].filter(Boolean).join(' · '),
              task.notes && <span className="ui-prewrap">{task.notes}</span>,
            ]}
          />
        )
      })}
    </Rows>
  )
}
