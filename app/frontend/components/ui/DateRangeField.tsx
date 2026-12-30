import { useEffect, useId, useRef, useState, type KeyboardEvent, type ReactNode } from 'react'

import { addDays, addMonths, capital, dayLabel, daysBetween, monthLabel, monthOf, monthWeeks, MONTHS, sameDayIn, WEEKDAYS, weekdayOf } from '../../utils/month'
import { plural } from '../../utils/plural'
import { Button, IconButton } from './Button'
import { Popover } from './Popover'

type End = 'from' | 'to'

// UNE PÉRIODE, choisie d'un trait sur deux mois côte à côte (Michael,
// 2026-12-30, « semblable à celui d'Airbnb ») : l'arrivée, puis le départ, la
// durée suit sous la souris. Deux fois le même jour : une venue à la journée.
// Un jour avant l'arrivée recommence la période. Les jours passés restent
// ouverts : l'équipe note aussi après coup.
//
// `onFrom` et `onTo` séparés : à l'écran de dire ce que devient le départ quand
// l'arrivée bouge. `beside` : un champ à droite de chaque date (son heure),
// l'arrivée et le départ passent alors chacun sur sa ligne. Au clavier : flèches, Début, Fin, Page haut et Page bas.
export function DateRangeField({
  from,
  to,
  onFrom,
  onTo,
  onClear,
  labels = { from: 'Arrivée', to: 'Départ' },
  beside,
  error,
  today = localToday(),
}: {
  from: string
  to: string
  onFrom: (date: string) => void
  onTo: (date: string) => void
  onClear: () => void
  labels?: { from: string; to: string }
  beside?: { from: ReactNode; to: ReactNode }
  error?: string
  today?: string
}) {
  const id = useId()
  const box = useRef<HTMLDivElement>(null)
  const fields = { from: useRef<HTMLButtonElement>(null), to: useRef<HTMLButtonElement>(null) }
  const [picking, setPicking] = useState<End | null>(null)

  const close = () => {
    if (picking) fields[picking].current?.focus({ preventScroll: true })
    setPicking(null)
  }
  const pick = (date: string) => {
    if (picking === 'to' && from && date >= from) {
      onTo(date)
      return close()
    }
    onFrom(date)
    setPicking('to')
  }
  const field = (end: End, value: string) => (
    <div className="ui-field">
      <label className="ui-label" htmlFor={`${id}-${end}`}>
        {labels[end]}
      </label>
      <button
        ref={fields[end]}
        id={`${id}-${end}`}
        type="button"
        className={`ui-input ui-dr-f${value ? '' : ' is-empty'}${picking === end ? ' is-on' : ''}`}
        aria-haspopup="dialog"
        aria-expanded={picking === end}
        aria-invalid={(end === 'to' && error !== undefined) || undefined}
        aria-describedby={end === 'to' && error ? `${id}-help` : undefined}
        onClick={() => (picking === end ? close() : setPicking(end))}
      >
        {value ? shortLabel(value) : 'Choisir'}
      </button>
    </div>
  )
  return (
    <div className="ui-dr-w">
      <div className={beside ? 'ui-dr is-lines' : 'ui-dr'} ref={box}>
        {field('from', from)}
        {beside?.from}
        {field('to', to)}
        {beside?.to}
      </div>
      {error && (
        <p id={`${id}-help`} className="ui-error">
          {error}
        </p>
      )}
      {picking && (
        <Popover anchor={box} onClose={close} width={Math.min(660, window.innerWidth - 16)} label="Choisir les dates">
          <Months
            from={from}
            to={to}
            picking={picking}
            today={today}
            ask={picking === 'to' && from ? labels.to : labels.from}
            onPick={pick}
            onClose={close}
            onClear={() => {
              onClear()
              setPicking('from')
            }}
          />
        </Popover>
      )}
    </div>
  )
}

function Months({ from, to, picking, today, ask, onPick, onClear, onClose }: { from: string; to: string; picking: End; today: string; ask: string; onPick: (date: string) => void; onClear: () => void; onClose: () => void }) {
  const start = (picking === 'to' ? to || from : from) || today
  const [cursor, setCursor] = useState(start)
  const [month, setMonth] = useState(() => {
    const first = monthOf(from && from <= start ? from : start)
    return monthOf(start) > addMonths(first, 1) ? addMonths(monthOf(start), -1) : first
  })
  const [over, setOver] = useState<string | null>(null)
  const grid = useRef<HTMLDivElement>(null)
  const refocus = useRef(true)
  const months = [month, addMonths(month, 1)]

  // Le focus suit le jour, à l'ouverture comme au clavier. Le mois choisi à la
  // souris (flèches d'en-tête) ne le déplace pas.
  useEffect(() => {
    if (!refocus.current) return
    refocus.current = false
    grid.current?.querySelector<HTMLElement>(`[data-day="${cursor}"]`)?.focus({ preventScroll: true })
  }, [cursor, month])

  const show = (wanted: string) => {
    if (wanted < months[0]) setMonth(wanted)
    else if (wanted > months[1]) setMonth(addMonths(wanted, -1))
  }
  const onKeyDown = (event: KeyboardEvent<HTMLDivElement>) => {
    const day = (event.target as HTMLElement).dataset.day
    const next = day && !event.metaKey && !event.ctrlKey && !event.altKey && move(day, event.key)
    if (!next) return
    event.preventDefault()
    refocus.current = true
    setCursor(next)
    setOver(next)
    show(monthOf(next))
  }

  // En choisissant le départ, la période va jusqu'au jour survolé.
  const end = picking === 'to' && over && from && over >= from ? over : to
  const nights = from && end && end >= from ? daysBetween(from, end) : null
  const tabStop = months.includes(monthOf(cursor)) ? cursor : `${month}-01`
  const look = (date: string) =>
    ['ui-dr-d', date === from && 'is-from', date === end && 'is-to', from && end && date > from && date < end && 'is-in', from && end && from < end && (date === from || date === end) && 'is-edge', date === today && 'is-today']
      .filter(Boolean)
      .join(' ')

  return (
    <div className="ui-dr-p">
      <div className="ui-dr-nav">
        <IconButton icon="left" label="Mois précédent" small onClick={() => setMonth(addMonths(month, -1))} />
        <p aria-live="polite">{ask}</p>
        <IconButton icon="right" label="Mois suivant" small onClick={() => setMonth(addMonths(month, 1))} />
      </div>
      <div className="ui-dr-ms" ref={grid} onKeyDown={onKeyDown} onMouseLeave={() => setOver(null)}>
        {months.map((shown) => (
          <div key={shown} className="ui-dr-m" role="group" aria-label={monthLabel(shown)}>
            <h3>{monthLabel(shown)}</h3>
            <div className="ui-dr-g">
              {WEEKDAYS.map((name) => (
                <span key={name} aria-hidden="true">
                  {name.slice(0, 2)}
                </span>
              ))}
              {monthWeeks(shown).flat().map((date) =>
                monthOf(date) === shown ? (
                  <button
                    key={date}
                    type="button"
                    className={look(date)}
                    data-day={date}
                    tabIndex={date === tabStop ? 0 : -1}
                    aria-pressed={date === from || date === to}
                    aria-current={date === today ? 'date' : undefined}
                    aria-label={`${dayLabel(date)} ${date.slice(0, 4)}`}
                    onMouseEnter={() => setOver(date)}
                    onClick={() => {
                      setCursor(date)
                      onPick(date)
                    }}
                  >
                    {Number(date.slice(8))}
                  </button>
                ) : (
                  <i key={date} />
                ),
              )}
            </div>
          </div>
        ))}
      </div>
      <div className="ui-dr-foot">
        <span>{nights === null ? 'Deux fois le même jour : à la journée.' : nights === 0 ? 'À la journée' : plural(nights, 'nuit')}</span>
        {(from || to) && (
          <Button small variant="ghost" onClick={onClear}>
            Effacer
          </Button>
        )}
        <Button small onClick={onClose}>
          Fermer
        </Button>
      </div>
    </div>
  )
}

function move(day: string, key: string): string | undefined {
  if (key === 'ArrowLeft') return addDays(day, -1)
  if (key === 'ArrowRight') return addDays(day, 1)
  if (key === 'ArrowUp') return addDays(day, -7)
  if (key === 'ArrowDown') return addDays(day, 7)
  if (key === 'Home') return addDays(day, -weekdayOf(day))
  if (key === 'End') return addDays(day, 6 - weekdayOf(day))
  if (key === 'PageUp') return sameDayIn(day, addMonths(monthOf(day), -1))
  if (key === 'PageDown') return sameDayIn(day, addMonths(monthOf(day), 1))
  return undefined
}

// « Jeu 31 déc 2026 »
function shortLabel(iso: string) {
  const month = MONTHS[Number(iso.slice(5, 7)) - 1]
  const short = month === 'juillet' ? 'juil' : month.length > 4 ? month.slice(0, month === 'février' ? 4 : 3) : month
  return `${capital(WEEKDAYS[weekdayOf(iso)].slice(0, 3))} ${Number(iso.slice(8))} ${short} ${iso.slice(0, 4)}`
}

// Le jour ici, pas en UTC : à minuit et demi, on est déjà demain.
function localToday() {
  const now = new Date()
  return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`
}
