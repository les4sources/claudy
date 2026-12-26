// Le mois d'un calendrier de créneaux : ses jours, son nom et les liens vers
// ses voisins (`Experiences::MonthNavigation`). Partagé par la liste des
// activités et la fiche d'une activité.
import { Link } from '@inertiajs/react'

import { keep } from '../../utils/visits'

export type Day = { date: string; weekday: string; number: number; label: string; weekend: boolean; today: boolean }

export type Month = {
  label: string
  previous: { label: string; href: string }
  next: { label: string; href: string }
  // Absent quand on regarde déjà le mois en cours.
  currentUrl: string | null
  days: Day[]
}

export function MonthNav({ month }: { month: Month }) {
  return (
    <nav className="ui-xp-months" aria-label="Mois affiché">
      <Link className="ui-btn ui-btn-s" href={month.previous.href} {...keep}>
        ← {month.previous.label}
      </Link>
      <b aria-live="polite">{month.label}</b>
      <Link className="ui-btn ui-btn-s" href={month.next.href} {...keep}>
        {month.next.label} →
      </Link>
      {month.currentUrl && (
        <Link className="ui-btn ui-btn-s ui-btn-g" href={month.currentUrl} {...keep}>
          Ce mois-ci
        </Link>
      )}
    </nav>
  )
}

// L'en-tête des jours, le même au-dessus des deux grilles.
export function DaysHead({ days, corner }: { days: Day[]; corner: string }) {
  return (
    <thead>
      <tr>
        <th scope="col">{corner}</th>
        {days.map((day) => (
          <th key={day.date} scope="col" className={dayClass(day)} aria-label={day.label}>
            <small>{day.weekday}</small>
            {day.number}
          </th>
        ))}
      </tr>
    </thead>
  )
}

export const dayClass = (day: Day) => [day.weekend && 'is-weekend', day.today && 'is-today'].filter(Boolean).join(' ') || undefined
