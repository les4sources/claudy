import { useState } from 'react'

import { dayState, findFormula } from './choices'
import { addDays, addMonths, hour, longDay, monthDays, monthLabel } from './dates'
import { Counter, Glyph, Pill, Questions, SectionTitle } from './parts'
import { monthsText } from './program'
import type { Catalog, StayChoices } from './types'

const WEEK = ['lu', 'ma', 'me', 'je', 've', 'sa', 'di']

type Props = {
  catalog: Catalog
  choices: StayChoices
  update: (patch: Partial<StayChoices>) => void
  onNext: () => void
  ready: boolean
}

// Étape 1 : la formule, les dates, le groupe.
export function StepStay({ catalog, choices, update, onNext, ready }: Props) {
  const [asked, setAsked] = useState(false)
  const formula = findFormula(catalog, choices.formula)

  return (
    <>
      <p className="mav-over">Mise au vert · réservation</p>
      <h1 className="mav-f mav-h1">Votre mise au vert aux 4 Sources</h1>
      <p className="mav-intro">
        Trois questions pour commencer. Vous voyez le prix au fil de vos choix, et rien n'est payé avant que nous ne confirmions.
      </p>
      <p className="mav-callout">
        <Glyph name="info" />
        Ce formulaire vous permet d’effectuer une demande de réservation ou de générer un devis.
      </p>
      <form
        className="mav-card mav-form"
        noValidate
        onSubmit={(event) => {
          event.preventDefault()
          if (ready) onNext()
          else setAsked(true)
        }}
      >
        <section>
          <SectionTitle icon="sparkles">Quelle formule ?</SectionTitle>
          <div className="mav-stack">
            {catalog.formulas.map((option) => (
              <label key={option.id} className="mav-opt">
                <input type="radio" name="formula" checked={option.id === formula.id} onChange={() => update({ formula: option.id })} />
                <span className="mav-opt-b">
                  <span className="mav-opt-h">
                    <b>{option.title}</b>
                    <small>{option.group}</small>
                  </span>
                  <small>{option.detail}</small>
                </span>
              </label>
            ))}
          </div>
        </section>

        <section>
          <SectionTitle icon="calendar">Quand ?</SectionTitle>
          <Dates catalog={catalog} choices={choices} update={update} />
          <p className="mav-hint">{formula.hours}</p>
          {asked && !ready && (
            <p className="mav-error" role="alert">
              {choices.mode === 'flexible' ? 'Choisissez au moins un mois.' : "Choisissez votre jour d'arrivée dans le calendrier."}
            </p>
          )}
        </section>

        <section>
          <SectionTitle icon="users">Combien êtes-vous ?</SectionTitle>
          <div className="mav-two">
            <Counter label="Participant·es" value={choices.people} min={formula.min} max={formula.max} onChange={(people) => update({ people })} />
            {formula.nights > 0 && (
              <Counter label="Dont qui dorment sur place" value={choices.sleepers} min={1} max={choices.people} onChange={(sleepers) => update({ sleepers })} />
            )}
          </div>
          <p className="mav-hint">{formula.capacity}</p>
        </section>

        <div className="mav-actions is-end">
          <button type="submit" className="mav-btn">
            Continuer <span aria-hidden="true">→</span>
          </button>
        </div>
      </form>
      <Questions />
    </>
  )
}

function Dates({ catalog, choices, update }: Pick<Props, 'catalog' | 'choices' | 'update'>) {
  const formula = findFormula(catalog, choices.formula)
  const exact = choices.mode === 'exact'
  const { arrival } = choices
  const end = arrival && addDays(arrival, formula.nights)
  const nights = `${formula.nights} ${formula.nights > 1 ? 'nuits' : 'nuit'} après`

  return (
    <div className="mav-dates">
      <div className="mav-dates-h">
        <div>
          <small>Arrivée</small>
          <b aria-live="polite">
            {exact ? (arrival ? longDay(arrival) : 'Choisissez un jour') : choices.months.length ? `En ${monthsText(choices.months)}` : 'Choisissez un mois'}
          </b>
        </div>
        <div>
          <small>Départ</small>
          <b>{exact ? (end ? `${longDay(end)}, ${hour(formula.ends)}` : '—') : formula.nights ? nights : 'Le jour même'}</b>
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
      {exact ? <Calendar catalog={catalog} choices={choices} update={update} /> : <Months catalog={catalog} choices={choices} update={update} />}
    </div>
  )
}

function Calendar({ catalog, choices, update }: Pick<Props, 'catalog' | 'choices' | 'update'>) {
  const formula = findFormula(catalog, choices.formula)
  const firstMonth = catalog.firstDay.slice(0, 7)
  const lastMonth = addMonths(catalog.lastDay.slice(0, 7), -1)
  const [month, setMonth] = useState(() => {
    const wanted = choices.arrival?.slice(0, 7) ?? firstMonth
    return wanted > lastMonth ? lastMonth : wanted
  })
  const { arrival, margin } = choices
  const end = arrival && addDays(arrival, formula.nights)
  // On n'explique les dates barrées que si on en voit une.
  const someFull = [month, addMonths(month, 1)].some((shown) => monthDays(shown).some((day) => day && dayState(catalog, choices, day) === 'full'))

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
                  const state = dayState(catalog, choices, day)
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
          Touchez votre jour d’arrivée, le départ suit votre formule.
          {formula.nights > 0 && ' Les séjours avec nuit ont lieu entre le lundi et le jeudi.'}
          {someFull && ` Date barrée : nous sommes complets ce jour-là${formula.nights > 0 ? ' pour un groupe comme le vôtre' : ''}.`}
        </p>
      </div>
      <div className="mav-margin">
        <div>
          <b>Quelques jours plus tôt ou plus tard ?</b>
          <small>La durée reste la même{formula.nights > 0 && ', toujours entre un lundi et un jeudi'}.</small>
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

function Months({ catalog, choices, update }: Pick<Props, 'catalog' | 'choices' | 'update'>) {
  const formula = findFormula(catalog, choices.formula)
  const months = Array.from({ length: 12 }, (_, index) => addMonths(catalog.firstDay.slice(0, 7), index))
  const toggle = (month: string) =>
    update({ months: choices.months.includes(month) ? choices.months.filter((chosen) => chosen !== month) : [...choices.months, month] })

  return (
    <div className="mav-flex">
      <b>Quels mois vous conviennent ?</b>
      <div className="mav-pills">
        {months.map((month) => (
          <Pill key={month} on={choices.months.includes(month)} onClick={() => toggle(month)}>{monthLabel(month)}</Pill>
        ))}
      </div>
      {formula.nights === 0 ? (
        <>
          <b>À quel moment ?</b>
          <div className="mav-pills">
            {catalog.moments.map((moment) => (
              <Pill key={moment.id} on={choices.moment === moment.id} onClick={() => update({ moment: moment.id })}>{moment.label}</Pill>
            ))}
          </div>
        </>
      ) : (
        <p className="mav-hint">Les séjours avec nuit ont lieu entre le lundi et le jeudi.</p>
      )}
      <p className="mav-hint">Nous vous proposons des dates libres. Le prix affiché ensuite sera une estimation.</p>
    </div>
  )
}
