// La ligne « Airbnb » au pied d'une semaine : les réservations qu'Airbnb annonce,
// pour vérifier qu'elles sont toutes encodées (Michael, 2026-12-27). Absente
// d'une semaine sans réservation Airbnb.
import { Icon, OPEN_STAY, PlatformIcon } from '../ui'
import { weekPieces } from '../ui/calendar_lanes'
import type { AirbnbReservation } from './types'

const ICONS = { ok: 'check', dates: 'swap', missing: 'plus' } as const

export function AirbnbRow({ reservations, monday }: { reservations: AirbnbReservation[]; monday: string }) {
  const pieces = weekPieces(reservations.map((reservation) => ({ ...reservation, overnight: true })), monday)
  if (pieces.length === 0) return null
  return (
    <div className="ui-ag-abnb" role="group" aria-label="Réservations Airbnb">
      <div className="ui-ag-abnb-h" aria-hidden="true">
        <PlatformIcon platform="airbnb" />
        Airbnb
      </div>
      <div className="ui-ag-abnb-l">
        {pieces.map(({ event, from, to, lane, before, after }) => {
          const span = to - from + 1
          const common = {
            className: ['ui-rib', 'ui-abnb', `ui-abnb-${event.status}`, before && 'is-cl', after && 'is-cr', span <= 2 && 'is-short', span === 1 && 'is-tiny']
              .filter(Boolean)
              .join(' '),
            style: { gridColumn: `${from} / span ${span}`, gridRow: lane + 1 },
            title: event.label,
          }
          const content = (
            <>
              <Icon name={ICONS[event.status]} size={15} />
              <span className="ui-rib-t">
                <b>{event.title}</b>
                <small>{[event.statusLabel, event.code].filter(Boolean).join(' · ')}</small>
              </span>
            </>
          )
          if (event.stayUrl) {
            return (
              <a key={event.id} {...common} href={event.stayUrl} aria-label={event.label} {...OPEN_STAY}>
                {content}
              </a>
            )
          }
          if (!event.url) {
            return (
              <span key={event.id} {...common}>
                {content}
              </span>
            )
          }
          const outside = event.status === 'missing' && { target: '_blank', rel: 'noreferrer' }
          return (
            <a key={event.id} {...common} href={event.url} aria-label={event.label} {...outside}>
              {content}
            </a>
          )
        })}
      </div>
    </div>
  )
}
