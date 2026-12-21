import { Link, router } from '@inertiajs/react'
import { useEffect, useId, useRef, type CSSProperties, type KeyboardEvent, type ReactNode } from 'react'

import { addDays, addMonths, capital, dayLabel, monthLabel, monthOf, monthWeeks, rangeLabel, sameDayIn, WEEKDAYS } from '../../utils/month'
import { keep } from '../../utils/visits'
import { isOn, lastDay, weekPieces, type Piece } from './calendar_lanes'
import { familyOf, type Family } from './family'
import { STATUS_SHAPES, type IconName, type StatusKind } from './glyphs'
import { Icon } from './Icon'
import { Row, Rows } from './Rows'
import { Status } from './Status'

export type CalendarEvent = {
  id: string | number
  title: string
  icon: IconName
  // Premier et dernier jour, compris (`2027-01-08`). Sans `end`, un seul jour.
  start: string
  end?: string
  // Une nuitée : `end` est le jour du DÉPART. Le ruban va du milieu de
  // l'arrivée au milieu du départ.
  overnight?: boolean
  // Une précision courte (« 8 personnes », « 10h »).
  detail?: string
  status?: { kind: StatusKind; label: string }
  href?: string
}

const FAMILY_NAMES: Record<Family, string> = { stay: 'Séjour', table: 'Repas', activity: 'Activité', money: 'Argent' }

// Un MOIS, du lundi au dimanche : ce qui dure est un ruban qui traverse les
// jours. La teinte et le pictogramme disent de quoi on parle (`family.ts`), la
// forme dit l'état ; le jaune plein, « ça attend » (`todo`).
//
// Tout est dans l'adresse : `hrefFor(mois, jour)` donne celle d'un mois, ou
// d'un jour choisi, dont la liste s'ouvre sous la grille. Rails envoie ce qui
// touche les semaines AFFICHÉES : du lundi avant le 1er au dimanche après le
// dernier jour, pas seulement le mois.
//
// À l'étroit (téléphone, colonne), les rubans deviennent des traits et la
// liste du jour prend le relais. Au clavier, un seul arrêt de tabulation pour
// les jours : flèches, Début, Fin, Page haut et Page bas (mois).
export function MonthCalendar({
  month,
  day,
  today,
  events,
  hrefFor,
  maxLanes = 3,
  actions,
}: {
  month: string
  day?: string
  today: string
  events: CalendarEvent[]
  hrefFor: (month: string, day?: string) => string
  // Au-delà, « + 2 autres » mène à la liste du jour.
  maxLanes?: number
  actions?: ReactNode
}) {
  const titleId = useId()
  const grid = useRef<HTMLDivElement>(null)
  const refocus = useRef<string | null>(null)
  const weeks = monthWeeks(month)
  const inMonth = weeks.flat().filter((date) => monthOf(date) === month)
  const on = (date: string) => events.filter((event) => isOn(event, date))
  const isEmpty = !inMonth.some((date) => on(date).length > 0)
  // Sans jour choisi, à l'étroit, la liste montre aujourd'hui ou le premier
  // jour où il se passe quelque chose.
  const shown = day ?? (monthOf(today) === month ? today : inMonth.find((date) => on(date).length > 0))
  const isNow = shown === today
  const tabStop = shown && weeks.flat().includes(shown) ? shown : inMonth[0]

  // Changer de mois refait la grille : le focus suit le jour.
  useEffect(() => {
    if (!refocus.current) return
    dayLink(grid.current, refocus.current)?.focus({ preventScroll: true })
    refocus.current = null
  }, [month, day])

  const onKeyDown = (event: KeyboardEvent<HTMLDivElement>) => {
    const from = (event.target as HTMLElement).dataset.day
    if (!from || event.metaKey || event.ctrlKey || event.altKey) return
    const paged = event.key === 'PageUp' ? -1 : event.key === 'PageDown' ? 1 : 0
    const to = paged ? sameDayIn(from, addMonths(monthOf(from), paged)) : step(from, event.key, weeks)
    if (!to) return
    event.preventDefault()
    const link = dayLink(grid.current, to)
    if (link && !paged) return link.focus()
    refocus.current = to
    router.visit(hrefFor(monthOf(to), to), keep)
  }

  return (
    <section className="ui-cal" aria-labelledby={titleId}>
      <header className="ui-cal-h">
        <div className="ui-cal-nav">
          <Link className="ui-ibtn ui-ibtn-o" href={hrefFor(addMonths(month, -1))} aria-label={`Mois précédent, ${monthLabel(addMonths(month, -1)).toLowerCase()}`} {...keep}>
            <Icon name="left" size={18} />
          </Link>
          <h2 className="ui-cal-t" id={titleId} aria-live="polite">
            {monthLabel(month)}
          </h2>
          <Link className="ui-ibtn ui-ibtn-o" href={hrefFor(addMonths(month, 1))} aria-label={`Mois suivant, ${monthLabel(addMonths(month, 1)).toLowerCase()}`} {...keep}>
            <Icon name="right" size={18} />
          </Link>
        </div>
        <div className="ui-cal-act">
          <Link className={`ui-btn${isNow ? ' is-now' : ''}`} href={hrefFor(monthOf(today), today)} aria-current={day === today ? 'date' : undefined} {...keep}>
            Aujourd’hui
          </Link>
          {actions}
        </div>
      </header>

      <div className="ui-cal-g" ref={grid} onKeyDown={onKeyDown}>
        <div className="ui-cal-wd" aria-hidden="true">
          {WEEKDAYS.map((name) => (
            <span key={name}>
              {capital(name).slice(0, 3)}
              <i>{name.slice(3)}</i>
            </span>
          ))}
        </div>
        {weeks.map((week) => {
          const pieces = weekPieces(events, week[0])
          const visible = pieces.filter((piece) => piece.lane < maxLanes)
          const hidden = pieces.filter((piece) => piece.lane >= maxLanes)
          const rows = Math.max(0, ...visible.map((piece) => piece.lane + 1))
          return (
            <div className="ui-cal-w" role="group" aria-label={`Semaine du ${dayLabel(week[0]).toLowerCase()}`} key={week[0]}>
              <div className="ui-cal-ds">
                {week.map((date) => {
                  const list = on(date)
                  return (
                    <Link
                      key={date}
                      href={hrefFor(monthOf(date), date)}
                      className={['ui-cal-d', monthOf(date) !== month && 'is-out', date === today && 'is-today', date === day && 'is-sel', !day && date === shown && 'is-shown'].filter(Boolean).join(' ')}
                      data-day={date}
                      tabIndex={date === tabStop ? 0 : -1}
                      aria-current={date === day ? 'true' : undefined}
                      aria-label={`${dayLabel(date)}${date === today ? ', aujourd’hui' : ''}, ${tally(list)}`}
                      onClick={() => (refocus.current = date)}
                      {...keep}
                    >
                      <b>{Number(date.slice(8))}</b>
                    </Link>
                  )
                })}
              </div>
              <div className="ui-cal-bars" aria-hidden="true">
                {pieces.map((piece) => (
                  <i key={piece.event.id} className={look(piece)} style={place(piece)} />
                ))}
              </div>
              {pieces.length > 0 && (
                <ul className="ui-cal-l">
                  {visible.map((piece) => (
                    <li key={piece.event.id} style={place(piece)}>
                      <Ribbon piece={piece} />
                    </li>
                  ))}
                  {week.map((date, index) => {
                    const rest = hidden.filter((piece) => isOn(piece.event, date)).map((piece) => piece.event)
                    const more = rest.length
                    // Ce qui attend ne se cache pas : le lien s'allume.
                    return more === 0 ? null : (
                      <li key={date} style={{ gridColumn: `${index * 2 + 1} / span 2`, gridRow: rows + 1 }}>
                        <Link className={`ui-cal-more${waitingIn(rest) ? ' is-todo' : ''}`} href={hrefFor(monthOf(date), date)} aria-label={`${more} autre${more > 1 ? 's' : ''}${waitingWords(rest)}, ${dayLabel(date).toLowerCase()}`} {...keep}>
                          + {more} autre{more > 1 ? 's' : ''}
                        </Link>
                      </li>
                    )
                  })}
                </ul>
              )}
            </div>
          )
        })}
      </div>

      {isEmpty && <p className="ui-empty">Rien en {monthLabel(month).toLowerCase()}.</p>}
      <Legend events={events.filter((event) => weeks.some((week) => event.start <= week[6] && lastDay(event) >= week[0]))} />
      {shown && !(isEmpty && !day) && (
        <div className={`ui-cal-p${day ? '' : ' is-auto'}`}>
          <h3 className="ui-cal-pt" aria-live="polite">
            {dayLabel(shown)}
          </h3>
          {on(shown).length === 0 ? (
            <p className="ui-empty">Rien ce jour-là.</p>
          ) : (
            <Rows>
              {on(shown).map((event) => (
                <Row
                  key={event.id}
                  icon={event.icon}
                  title={event.title}
                  href={event.href}
                  sub={[event.detail, lastDay(event) > event.start && moment(event, shown)]}
                  status={event.status && <Status {...event.status} />}
                />
              ))}
            </Rows>
          )}
        </div>
      )}
    </section>
  )
}

function Ribbon({ piece }: { piece: Piece<CalendarEvent> }) {
  const { event, before } = piece
  const length = piece.to - piece.from + 1
  const className = ['ui-cal-r', look(piece), length === 1 && 'is-tiny', length <= 2 && 'is-short'].filter(Boolean).join(' ')
  const content = (
    <>
      <Icon name={event.icon} size={15} />
      <span className="ui-cal-rt">
        <b>{event.title}</b>
        {event.detail && <small>{event.detail}</small>}
      </span>
      {event.status && <svg className="ui-cal-rs" viewBox="0 0 12 12" aria-hidden="true" dangerouslySetInnerHTML={{ __html: STATUS_SHAPES[event.status.kind] }} />}
      <span className="ui-sr">
        {event.status && `, ${event.status.label.toLowerCase()}`}, {rangeLabel(event.start, lastDay(event))}
        {before && ', suite'}
      </span>
    </>
  )
  return event.href ? (
    <a className={className} href={event.href} title={event.title}>
      {content}
    </a>
  ) : (
    <span className={className} title={event.title}>
      {content}
    </span>
  )
}

// Seulement ce qu'on voit ce mois-ci : une légende de tout ne se lit plus.
function Legend({ events }: { events: CalendarEvent[] }) {
  const families = [...new Map(events.flatMap((event) => (familyOf(event.icon) ? [[familyOf(event.icon) as Family, event.icon] as const] : [])))]
  const states = [...new Map(events.flatMap((event) => (event.status ? [[event.status.kind, event.status.label] as const] : [])))]
  if (families.length + states.length === 0) return null
  return (
    <ul className="ui-cal-lg" aria-label="Légende">
      {families.map(([family, icon]) => (
        <li key={family}>
          <span className={`ui-cal-li ui-fam-${family}`}>
            <Icon name={icon} size={14} />
          </span>
          {FAMILY_NAMES[family]}
        </li>
      ))}
      {states.map(([kind, label]) => (
        <li key={kind}>
          <span className={`ui-cal-li is-${kind}`}>
            <svg viewBox="0 0 12 12" width="12" height="12" aria-hidden="true" dangerouslySetInnerHTML={{ __html: STATUS_SHAPES[kind] }} />
          </span>
          {label}
        </li>
      ))}
    </ul>
  )
}

function look({ event, before, after }: Piece<CalendarEvent>) {
  const family = familyOf(event.icon)
  return [family ? `ui-fam-${family}` : 'is-plain', `is-${event.status?.kind ?? 'ok'}`, before && 'is-before', after && 'is-after'].filter(Boolean).join(' ')
}

const place = (piece: Piece<CalendarEvent>): CSSProperties => ({ gridColumn: `${piece.from} / ${piece.to + 1}`, gridRow: piece.lane + 1 })

const dayLink = (root: HTMLElement | null, date: string) => root?.querySelector<HTMLElement>(`[data-day="${date}"]`) ?? null

function step(from: string, key: string, weeks: string[][]) {
  if (key === 'ArrowLeft') return addDays(from, -1)
  if (key === 'ArrowRight') return addDays(from, 1)
  if (key === 'ArrowUp') return addDays(from, -7)
  if (key === 'ArrowDown') return addDays(from, 7)
  const week = weeks.find((days) => days.includes(from))
  if (key === 'Home') return week?.[0]
  if (key === 'End') return week?.[6]
  return undefined
}

function tally(events: CalendarEvent[]) {
  if (events.length === 0) return 'rien'
  return `${events.length} chose${events.length > 1 ? 's' : ''}${waitingWords(events)}`
}

const waitingIn = (events: CalendarEvent[]) => events.filter((event) => event.status?.kind === 'todo').length

function waitingWords(events: CalendarEvent[]) {
  const waiting = waitingIn(events)
  return waiting ? `, dont ${waiting} qui attend${waiting > 1 ? 'ent' : ''}` : ''
}

function moment(event: CalendarEvent, day: string) {
  const range = capital(rangeLabel(event.start, lastDay(event)))
  if (!event.overnight) return range
  if (day === event.start) return `${range} · arrivée ce jour-là`
  return day === lastDay(event) ? `${range} · départ ce jour-là` : range
}
