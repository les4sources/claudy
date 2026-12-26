import { useState } from 'react'

import type { DayState } from './choices'
import { addDays, addMonths, hour, longDay, monthDays, monthLabel } from './dates'
import { Counter, Glyph, Pill } from './parts'
import { monthsText } from './program'
import type { Choice } from './types'

const WEEK = ['lu', 'ma', 'me', 'je', 've', 'sa', 'di']
const choose = (tu: boolean) => (tu ? 'Choisis' : 'Choisissez')

type Picked = { mode: 'exact' | 'flexible'; arrival: string | null; margin: number; months: string[]; moment: string }
type Props = {
  catalog: { firstDay: string; lastDay: string; moments: Choice[] }
  choices: Picked
  update: (patch: Partial<Picked>) => void
  nights: number
  ends: string
  stateOf: (day: string) => DayState
  // La règle des jours d'arrivée, en une phrase ; vide = tous les jours.
  rule: string
  marginRule?: string
  tu?: boolean
}

// Le calendrier de deux mois ou les mois au choix, pour les mises au vert et les
// stages (`tu`). Chaque formulaire dit quels jours sont possibles (`stateOf`).
export function DatePicker(props: Props) {
  const { choices, update, nights: count, ends, tu = false } = props
  const exact = choices.mode === 'exact'
  const { arrival } = choices
  const end = arrival && addDays(arrival, count)
  const nights = `${count} ${count > 1 ? 'nuits' : 'nuit'} après`

  return (
    <div className="mav-dates">
      <div className="mav-dates-h">
        <div>
          <small>Arrivée</small>
          <b aria-live="polite">
            {exact ? (arrival ? longDay(arrival) : `${choose(tu)} un jour`) : choices.months.length ? `En ${monthsText(choices.months)}` : `${choose(tu)} un mois`}
          </b>
        </div>
        <div>
          <small>Départ</small>
          <b>{exact ? (end ? `${longDay(end)}, ${hour(ends)}` : '—') : count ? nights : 'Le jour même'}</b>
        </div>
        {arrival && (
          <button type="button" className="mav-link" onClick={() => update({ arrival: null })}>
            Effacer
          </button>
        )}
      </div>
      <div className="mav-dates-m">
        <div role="group" aria-label="Précision des dates" className="mav-seg">
          <button type="button" aria-pressed={exact} onClick={() => update({ mode: 'exact' })}>Je connais mes dates</button>
          <button type="button" aria-pressed={!exact} onClick={() => update({ mode: 'flexible' })}>Je suis flexible</button>
        </div>
      </div>
      {exact ? <Calendar {...props} /> : <Months {...props} />}
    </div>
  )
}

function Calendar({ catalog, choices, update, nights, stateOf, rule, marginRule, tu = false }: Props) {
  const firstMonth = catalog.firstDay.slice(0, 7)
  const lastMonth = addMonths(catalog.lastDay.slice(0, 7), -1)
  const [month, setMonth] = useState(() => {
    const wanted = choices.arrival?.slice(0, 7) ?? firstMonth
    return wanted > lastMonth ? lastMonth : wanted
  })
  const { arrival, margin } = choices
  const end = arrival && addDays(arrival, nights)
  // On n'explique les dates barrées que si on en voit une.
  const someFull = [month, addMonths(month, 1)].some((shown) => monthDays(shown).some((day) => day && stateOf(day) === 'full'))

  return (
    <>
      <div className="mav-cal">
        <button type="button" className="mav-round is-prev" aria-label="Mois précédent" disabled={month <= firstMonth} onClick={() => setMonth(addMonths(month, -1))}>
          <Glyph name="previous" size={18} />
        </button>
        <button type="button" className="mav-round is-next" aria-label="Mois suivant" disabled={month >= lastMonth} onClick={() => setMonth(addMonths(month, 1))}>
          <Glyph name="next" size={18} />
        </button>
        <div className="mav-months">
          {[month, addMonths(month, 1)].map((shown) => (
            <div key={shown}>
              <p className="mav-f mav-month">{monthLabel(shown)}</p>
              <div className="mav-grid">
                {WEEK.map((name) => <span key={name} className="mav-wd" aria-hidden="true">{name}</span>)}
                {monthDays(shown).map((day, index) => {
                  if (!day) return <span key={`vide-${index}`} />
                  const state = stateOf(day)
                  const edge = day === arrival || day === end
                  const inside = Boolean(arrival && end && day > arrival && day < end)
                  const range = arrival !== end && (day === arrival ? ' is-start' : day === end ? ' is-end' : inside ? ' is-in' : '')
                  const note = state === 'full' ? ', complet' : state === 'off' ? ', indisponible' : ''
                  return (
                    <span key={day} className={`mav-dc${range || ''}`}>
                      <button
                        type="button"
                        className={`mav-day is-${state}${edge ? ' is-edge' : ''}`}
                        aria-label={`${longDay(day)} ${day.slice(0, 4)}${note}`}
                        aria-pressed={day === arrival}
                        disabled={state !== 'free'}
                        onClick={() => update({ arrival: day })}
                      >
                        {Number(day.slice(8))}
                      </button>
                    </span>
                  )
                })}
              </div>
            </div>
          ))}
        </div>
        <p className="mav-hint">
          {tu ? 'Touche ton jour d’arrivée, le départ suit la durée choisie.' : 'Touchez votre jour d’arrivée, le départ suit votre formule.'}
          {rule && ` ${rule}`}
          {someFull && ` Date barrée : nous sommes complets ce jour-là${nights > 0 ? ` pour un groupe comme le ${tu ? 'tien' : 'vôtre'}` : ''}.`}
        </p>
      </div>
      <div className="mav-margin">
        <div>
          <b>Quelques jours plus tôt ou plus tard ?</b>
          <small>La durée reste la même{marginRule}.</small>
        </div>
        <Counter
          label="Marge en jours" hideLabel unit="Un jour" value={margin} min={0} max={7}
          format={(days) => (days === 0 ? 'Non' : `± ${days} ${days > 1 ? 'jours' : 'jour'}`)}
          onChange={(days) => update({ margin: days })}
        />
      </div>
    </>
  )
}

function Months({ catalog, choices, update, nights, rule, tu = false }: Props) {
  const months = Array.from({ length: 12 }, (_, index) => addMonths(catalog.firstDay.slice(0, 7), index))
  const toggle = (month: string) =>
    update({ months: choices.months.includes(month) ? choices.months.filter((chosen) => chosen !== month) : [...choices.months, month] })

  return (
    <div className="mav-flex">
      <b>Quels mois {tu ? 'te' : 'vous'} conviennent ?</b>
      <div className="mav-pills">
        {months.map((month) => (
          <Pill key={month} on={choices.months.includes(month)} onClick={() => toggle(month)}>{monthLabel(month)}</Pill>
        ))}
      </div>
      {nights === 0 ? (
        <>
          <b>À quel moment ?</b>
          <div className="mav-pills">
            {catalog.moments.map((moment) => (
              <Pill key={moment.id} on={choices.moment === moment.id} onClick={() => update({ moment: moment.id })}>{moment.label}</Pill>
            ))}
          </div>
        </>
      ) : (
        rule && <p className="mav-hint">{rule}</p>
      )}
      <p className="mav-hint">Nous {tu ? 'te' : 'vous'} proposons des dates libres. Le prix affiché ensuite sera une estimation.</p>
    </div>
  )
}
