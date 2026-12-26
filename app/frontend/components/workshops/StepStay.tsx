import { useState } from 'react'

import { DatePicker } from '../retreats/DatePicker'
import { Counter, Glyph, Pill, Questions, SectionTitle } from '../retreats/parts'
import { campingOpen, datesReady, dayState, endsAt, findFormula, nightsOf } from './choices'
import { persons } from './program'
import type { Catalog, StayChoices } from './types'

type Props = {
  catalog: Catalog
  choices: StayChoices
  update: (patch: Partial<StayChoices>) => void
  onNext: () => void
  ready: boolean
}

// Étape 1 : le stage, la durée, les dates, le groupe.
export function StepStay({ catalog, choices, update, onNext, ready }: Props) {
  const [asked, setAsked] = useState(false)
  const formula = findFormula(catalog, choices.formula)
  const nights = nightsOf(catalog, choices)

  return (
    <>
      <p className="mav-over">Stages et formations · réservation</p>
      <h1 className="mav-f mav-h1">Organise ton stage aux 4 Sources</h1>
      <p className="mav-intro">
        Quelques questions pour commencer. Tu vois le prix au fil de tes choix, et rien n'est à payer avant que nous ne confirmions.
      </p>
      <p className="mav-callout">
        <Glyph name="info" />
        Ce formulaire te permet d’envoyer une demande de réservation ou de recevoir un devis.
      </p>
      <form
        className="mav-card mav-form"
        noValidate
        onSubmit={(event) => {
          event.preventDefault()
          if (ready) return onNext()
          setAsked(true)
          window.setTimeout(() => document.querySelector('[role="alert"]')?.scrollIntoView({ block: 'center' }), 0)
        }}
      >
        <section>
          <SectionTitle icon="sparkles">Quel stage prépares-tu ?</SectionTitle>
          <div className="mav-pills" role="group" aria-label="Type de stage">
            {catalog.types.map((type) => (
              <Pill key={type} on={choices.type === type} onClick={() => update({ type })}>{type}</Pill>
            ))}
          </div>
          {asked && choices.type === '' && <p className="mav-error" role="alert">Choisis le type de stage.</p>}
          <label className="mav-lab is-spaced" htmlFor="name">Son nom, ou un lien pour le découvrir</label>
          <input
            id="name" type="text" className="mav-in" maxLength={200} value={choices.name} placeholder="Facultatif"
            onChange={(event) => update({ name: event.target.value })}
          />
        </section>

        <section>
          <SectionTitle icon="clock">Pour combien de temps ?</SectionTitle>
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
          {formula.nights === null && (
            <div className="mav-spaced">
              <Counter
                label="Nombre de nuits" unit="Une nuit" value={choices.nights} min={1} max={catalog.maxNights}
                onChange={(count) => update({ nights: count })}
              />
            </div>
          )}
        </section>

        <section>
          <SectionTitle icon="calendar">Quand ?</SectionTitle>
          <DatePicker
            tu catalog={catalog} choices={choices} update={update} nights={nights} ends={endsAt(catalog, choices)}
            stateOf={(day) => dayState(catalog, choices, day)} rule={rule(choices, formula.arrivals, nights)}
          />
          <p className="mav-hint">{formula.hours}</p>
          {asked && !datesReady(choices) && (
            <p className="mav-error" role="alert">
              {choices.mode === 'flexible' ? 'Choisis au moins un mois.' : "Choisis ton jour d'arrivée dans le calendrier."}
            </p>
          )}
        </section>

        <Group catalog={catalog} choices={choices} update={update} />

        <div className="mav-actions is-end">
          <button type="submit" className="mav-btn">
            Continuer <span aria-hidden="true">→</span>
          </button>
        </div>
      </form>
      <Questions tu />
    </>
  )
}

const DAYS = ['dimanche', 'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi']

function rule(choices: StayChoices, arrivals: number[] | null, nights: number): string {
  const days = arrivals?.map((day) => DAYS[day])
  const arrival = days ? `L’arrivée est ${days.length > 1 ? `possible le ${days.slice(0, -1).join(', le ')} ou le ${days[days.length - 1]}` : `le ${days[0]}`}.` : ''
  const weekend = !arrivals && nights > 0 ? 'Le vendredi et le samedi se louent ensemble.' : ''
  const tents = choices.campers > 0 ? 'Avec des tentes, d’avril à octobre.' : ''
  return [arrival, weekend, tents].filter(Boolean).join(' ')
}

function Group({ catalog, choices, update }: Pick<Props, 'catalog' | 'choices' | 'update'>) {
  const formula = findFormula(catalog, choices.formula)
  const nights = nightsOf(catalog, choices)
  const tents = campingOpen(catalog, choices.arrival, nights)
  const home = choices.people - choices.sleepers - choices.campers

  return (
    <section>
      <SectionTitle icon="users">Combien serez-vous ?</SectionTitle>
      <div className="mav-three">
        <Counter label="Personnes en tout" value={choices.people} min={formula.min} max={formula.max} onChange={(people) => update({ people })} />
        <Counter label="Dont l'animation" value={choices.leaders} min={0} max={choices.people} onChange={(leaders) => update({ leaders })} />
        <Counter label="Dont enfants, ados" value={choices.children} min={0} max={choices.people} onChange={(children) => update({ children })} />
      </div>
      <p className="mav-hint">{formula.capacity}</p>
      {choices.children > 0 && (
        <div className="mav-spaced">
          <label className="mav-lab" htmlFor="childrenAges">Quel âge ont-ils ?</label>
          <input
            id="childrenAges" type="text" className="mav-in" maxLength={200} value={choices.childrenAges} placeholder="Ex. : de 8 à 12 ans"
            onChange={(event) => update({ childrenAges: event.target.value })}
          />
          <p className="mav-hint">L'encadrement reste le tien : le domaine a des mares sans clôture, les enfants ne s'y promènent jamais seuls.</p>
        </div>
      )}
      {nights > 0 && (
        <div className="mav-nest">
          <p className="mav-lab">Où dort le groupe ?</p>
          <div className="mav-two">
            <Counter
              label="Au gîte" value={choices.sleepers} min={1} max={Math.min(choices.people, catalog.maxBeds)}
              onChange={(sleepers) => update({ sleepers })}
            />
            <Counter
              label="Sous tente" value={choices.campers} min={0} max={tents ? Math.min(choices.people - choices.sleepers, catalog.maxCampers) : 0}
              onChange={(campers) => update({ campers })}
            />
          </div>
          <p className="mav-hint">
            {!tents ? "Les tentes sont les bienvenues d'avril à octobre. " : 'Les tentes se plantent dans la pâture réservée aux groupes. '}
            {home > 0 && `${persons(home)} ${home > 1 ? 'ne dorment' : 'ne dort'} pas sur place : ${home > 1 ? 'elles ne coûtent' : 'elle ne coûte'} rien de plus.`}
          </p>
        </div>
      )}
    </section>
  )
}
