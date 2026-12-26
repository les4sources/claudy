// Les disponibilités d'une activité, un mois entier : une colonne par jour, une
// ligne par heure de début. Un clic pose un créneau, un autre le retire ;
// seul un créneau déjà réservé demande avant. Données : `Experiences::ShowProps`.
import { router } from '@inertiajs/react'
import { useState } from 'react'

import { Confirm, Icon } from '../ui'
import { DaysHead, dayClass, type Day, type Month } from './months'

type Cell = { state: 'free' } | { state: 'past' } | { state: 'taken'; booked: number; url: string }

export type SlotCalendar = Month & {
  // `time` pour Rails (« 14:00 »), `label` à l'écran (« 14h »).
  rows: { time: string; label: string; cells: Cell[] }[]
  createUrl: string
}

export function SlotGrid({ calendar, editable }: { calendar: SlotCalendar; editable: boolean }) {
  const [busy, setBusy] = useState<string[]>([])
  const [removing, setRemoving] = useState<{ key: string; name: string; booked: number; url: string } | null>(null)

  // `async` : poser trois créneaux d'affilée n'annule pas les deux premiers.
  const visit = (key: string, url: string, options: Parameters<typeof router.visit>[1]) => {
    if (busy.includes(key)) return
    setBusy((keys) => [...keys, key])
    router.visit(url, {
      ...options,
      async: true,
      preserveScroll: true,
      preserveState: true,
      onFinish: () => setBusy((keys) => keys.filter((other) => other !== key)),
    })
  }

  const remove = (key: string, url: string) => visit(key, url, { method: 'delete' })

  const cell = (day: Day, row: SlotCalendar['rows'][number], value: Cell) => {
    const key = `${day.date} ${row.time}`
    const name = `${day.label} à ${row.label}`
    if (value.state === 'past' || !editable) {
      const taken = value.state === 'taken'
      return <span className={`ui-xp-slot${taken ? ' is-taken' : ''}`}>{taken ? <Taken booked={value.booked} name={name} /> : <span aria-hidden="true">·</span>}</span>
    }
    if (value.state === 'taken') {
      return (
        <button
          type="button"
          className="ui-xp-slot is-taken"
          title={`Retirer le créneau du ${name}`}
          aria-busy={busy.includes(key) || undefined}
          onClick={() => (value.booked > 0 ? setRemoving({ key, name, booked: value.booked, url: value.url }) : remove(key, value.url))}
        >
          <Taken booked={value.booked} name={name} />
        </button>
      )
    }
    return (
      <button
        type="button"
        className="ui-xp-slot"
        aria-label={`Poser un créneau le ${name}`}
        aria-busy={busy.includes(key) || undefined}
        onClick={() => visit(key, calendar.createUrl, { method: 'post', data: { experience_availability: { available_on: day.date, starts_at: row.time } } })}
      >
        +
      </button>
    )
  }

  return (
    <>
      <div className="ui-xp-grid" role="region" aria-label="Créneaux du mois" tabIndex={0}>
        <table>
          <DaysHead days={calendar.days} corner="Heure" />
          <tbody>
            {calendar.rows.map((row) => (
              <tr key={row.time}>
                <th scope="row">{row.label}</th>
                {row.cells.map((value, index) => (
                  <td key={calendar.days[index].date} className={dayClass(calendar.days[index])}>
                    {cell(calendar.days[index], row, value)}
                  </td>
                ))}
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <Confirm
        open={removing !== null}
        title="Retirer ce créneau ?"
        confirmLabel="Retirer le créneau"
        danger
        onCancel={() => setRemoving(null)}
        onConfirm={() => {
          if (removing) remove(removing.key, removing.url)
          setRemoving(null)
        }}
      >
        Le créneau du {removing?.name} a déjà {removing?.booked} participant{(removing?.booked ?? 0) > 1 ? 's' : ''}. Ses réservations partent avec lui.
      </Confirm>
    </>
  )
}

function Taken({ booked, name }: { booked: number; name: string }) {
  return (
    <>
      <span className="ui-sr">Créneau posé le {name}</span>
      {booked > 0 ? <span title={`${booked} participant${booked > 1 ? 's' : ''}`}>{booked}</span> : <Icon name="check" size={14} />}
    </>
  )
}
