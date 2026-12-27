import type { ReactNode } from 'react'

import { ActionButton, Badge, Button, Card, Empty, OPEN_STAY, Row, Rows } from '../ui'

export type Meal = {
  id: number
  title: string
  client: string
  people: string
  date: string
  notes: string | null
  trio: boolean
  stay: boolean
  url: string
}
export type KitchenWork = {
  pending: (Meal & { acceptUrl: string | null; refuseUrl: string | null })[]
  days: { label: string; covers: number; orders: Meal[] }[]
  unconfirmed: (Meal & { since: string })[]
  url: string
}

const join = (parts: (string | null)[]) => parts.filter(Boolean).join(' · ')

function MealRow({ meal, lines, aside }: { meal: Meal; lines: (string | null)[]; aside?: ReactNode }) {
  return (
    <Row
      icon="utensils"
      title={meal.title}
      href={meal.url}
      link={meal.stay ? OPEN_STAY : undefined}
      sub={[...lines, meal.notes, meal.trio && <Badge>Trio</Badge>]}
      aside={aside}
    />
  )
}

// Ce qui attend SA réponse. Répondre se fait d'ici.
export function Pending({ kitchen }: { kitchen: KitchenWork }) {
  return (
    <Card title="À traiter" waiting={kitchen.pending.length}>
      {kitchen.pending.length === 0 ? (
        <Empty>Aucune demande n’attend de réponse.</Empty>
      ) : (
        <Rows>
          {kitchen.pending.map((meal) => (
            <MealRow
              key={meal.id}
              meal={meal}
              lines={[join([meal.date, meal.people]), meal.client]}
              aside={
                meal.acceptUrl &&
                meal.refuseUrl && (
                  <span className="ui-row-act">
                    <ActionButton small href={meal.acceptUrl} method="patch">
                      Ok !
                    </ActionButton>
                    <Button small variant="ghost" href={meal.refuseUrl}>
                      Pas possible
                    </Button>
                  </span>
                )
              }
            />
          ))}
        </Rows>
      )}
    </Card>
  )
}

// Les services acceptés, un jour à la fois, avec les couverts du jour.
export function Upcoming({ kitchen }: { kitchen: KitchenWork }) {
  return (
    <Card title="Mes prochains services">
      {kitchen.days.length === 0 && <Empty>Aucun service à venir.</Empty>}
      {kitchen.days.map((day) => (
        <div className="ui-dash-day" key={day.label}>
          <h3>
            {day.label}
            <span>
              {day.covers} couvert{day.covers > 1 ? 's' : ''}
            </span>
          </h3>
          <Rows>
            {day.orders.map((meal) => (
              <MealRow key={meal.id} meal={meal} lines={[join([meal.people, meal.client])]} />
            ))}
          </Rows>
        </div>
      ))}
      <a className="ui-card-link ui-card-foot" href={kitchen.url}>
        Ouvrir la cuisine
      </a>
    </Card>
  )
}

export function Unconfirmed({ kitchen }: { kitchen: KitchenWork }) {
  return (
    <Card title="En attente du client">
      {kitchen.unconfirmed.length === 0 ? (
        <Empty>Rien en attente du client.</Empty>
      ) : (
        <Rows>
          {kitchen.unconfirmed.map((meal) => (
            <MealRow key={meal.id} meal={meal} lines={[join([meal.date, meal.people]), join([meal.client, `en attente ${meal.since}`])]} />
          ))}
        </Rows>
      )}
    </Card>
  )
}
