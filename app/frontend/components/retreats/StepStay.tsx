import { useState } from 'react'

import { dayState, findFormula } from './choices'
import { DatePicker } from './DatePicker'
import { Counter, Glyph, Questions, SectionTitle } from './parts'
import type { Catalog, StayChoices } from './types'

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
          <DatePicker
            catalog={catalog} choices={choices} update={update} nights={formula.nights} ends={formula.ends}
            stateOf={(day) => dayState(catalog, choices, day)}
            rule={formula.nights > 0 ? 'Les séjours avec nuit ont lieu entre le lundi et le jeudi.' : ''}
            marginRule={formula.nights > 0 ? ', toujours entre un lundi et un jeudi' : ''}
          />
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
