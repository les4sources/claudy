import type { ReactNode } from 'react'

import { formatCents } from '../../utils/money'
import { findFormula, fits, hallFree, offeredSlots, placeFree, proposedLodging } from './choices'
import { addDays, longDay, shortDay } from './dates'
import { Budget, Counter, Glyph, Pill, Programme, SectionTitle } from './parts'
import { stayLine } from './program'
import type { Catalog, Estimate, Slot, StayChoices } from './types'

type Props = {
  catalog: Catalog
  choices: StayChoices
  update: (patch: Partial<StayChoices>) => void
  estimate: Estimate | null
  estimateState: 'loading' | 'ready' | 'failed'
  onNext: () => void
  onBack: () => void
}

type Part = Pick<Props, 'catalog' | 'choices' | 'update'>

// Étape 2 : le gîte, la salle, les activités, et le récapitulatif chiffré.
export function StepProgram({ catalog, choices, update, estimate, estimateState, onNext, onBack }: Props) {
  const formula = findFormula(catalog, choices.formula)
  const part = { catalog, choices, update }

  return (
    <>
      <h1 className="mav-f mav-h1">Votre programme</h1>
      <p className="mav-intro">{stayLine(choices, catalog)}</p>
      <div className="mav-cols">
        <div className="mav-main">
          {formula.nights > 0 && <Sleep {...part} />}
          <Work {...part} />
          <Activities {...part} />
          {catalog.meals.length > 0 && <Meals {...part} />}
        </div>
        <aside className="mav-card mav-aside" aria-labelledby="recap">
          <h2 id="recap" className="mav-f">Récapitulatif</h2>
          <p className="mav-aside-s">{formula.title} · {choices.people} {choices.people > 1 ? 'personnes' : 'personne'}</p>
          <Programme choices={choices} catalog={catalog} />
          <div className={`mav-box${estimateState === 'loading' ? ' is-stale' : ''}`} aria-live="polite">
            {estimate && estimateState !== 'failed' ? (
              <>
                <Budget estimate={estimate} />
                {choices.mode === 'flexible' && <p className="mav-box-n">Estimation, le temps de fixer vos dates.</p>}
                <p className="mav-box-n">
                  Acompte à la confirmation : {formatCents(estimate.depositCents)}, soit 50 % {formula.nights > 0 ? 'du logement et de la salle' : 'de la salle'}
                </p>
                {estimate.cautionCents > 0 && <p className="mav-box-n">Caution disc-golf : {formatCents(estimate.cautionCents)}, hors total</p>}
              </>
            ) : (
              <p className="mav-box-n">
                {estimateState === 'failed' ? "Le prix n'a pas pu être calculé. Vérifiez votre connexion ; vous pouvez continuer." : 'Calcul du prix…'}
              </p>
            )}
          </div>
          <button type="button" className="mav-btn is-wide" onClick={onNext}>
            Continuer vers mes coordonnées <span aria-hidden="true">→</span>
          </button>
          <button type="button" className="mav-link is-center" onClick={onBack}>← Modifier formule, dates ou groupe</button>
        </aside>
      </div>
    </>
  )
}

function Notes({ children }: { children: ReactNode }) {
  return <ul className="mav-notes">{children}</ul>
}

function Sleep({ catalog, choices, update }: Part) {
  const { nights } = findFormula(catalog, choices.formula)
  const proposed = proposedLodging(catalog, choices)
  const { arrival } = choices
  const tinyFree = catalog.tiny && (!arrival || placeFree(catalog.tiny, arrival, nights))

  return (
    <section className="mav-card">
      <SectionTitle icon="house">Où dormir</SectionTitle>
      <p className="mav-hint is-lead">Nous vous proposons le gîte adapté à votre groupe. Vous pouvez en choisir un autre.</p>
      <div className="mav-three">
        {catalog.lodgings.map((lodging) => {
          const small = !fits(lodging, choices.sleepers)
          const taken = !small && arrival !== null && !placeFree(lodging, arrival, nights)
          const free = arrival ? 'ibre à vos dates' : ''
          return (
            <label key={lodging.id} className="mav-opt is-col">
              <span className="mav-opt-r">
                <input
                  type="radio" name="lodging" checked={choices.lodgingId === lodging.id} disabled={small || taken}
                  onChange={() => update({ lodgingId: lodging.id })}
                />
                <b>{lodging.name}</b>
              </span>
              <small>{lodging.detail}</small>
              {small && <small>Trop petit pour {choices.sleepers}</small>}
              {taken && <small>Complet à vos dates</small>}
              {lodging.id === proposed?.id ? (
                <span className="mav-tag">Proposé{free && ` · l${free}`}</span>
              ) : (
                !small && !taken && free && <small>L{free}</small>
              )}
            </label>
          )
        })}
      </div>
      <Notes>
        <li><Glyph name="check" /><span><b>Draps de lit inclus</b> dans chaque gîte</span></li>
        <li><Glyph name="bag" /><span><b>À apporter :</b> serviettes de bain et nécessaire de toilette</span></li>
      </Notes>
      <label className="mav-check">
        <input type="checkbox" checked={choices.facilitator} onChange={(event) => update({ facilitator: event.target.checked })} />
        Nous venons avec un·e facilitateur·rice qui dort sur place
      </label>
      {choices.facilitator && catalog.tiny && (
        <label className="mav-opt">
          <input type="checkbox" checked={choices.tiny} disabled={!tinyFree} onChange={(event) => update({ tiny: event.target.checked })} />
          <span className="mav-opt-b">
            <b>La tiny house, un logement insolite</b>
            <small>
              {tinyFree ? 'Facultatif. Sans la tiny house, cette personne dort au gîte avec le groupe.' : 'Complète à vos dates : cette personne dort au gîte avec le groupe.'}
            </small>
          </span>
          <b className="mav-price">{euros(catalog.tiny.nightCents)} / nuit</b>
        </label>
      )}
    </section>
  )
}

function Work({ catalog, choices, update }: Part) {
  const formula = findFormula(catalog, choices.formula)
  const toggle = (day: string, slot: Slot) => {
    const parts = choices.slots[day] ?? []
    update({ slots: { ...choices.slots, [day]: parts.includes(slot) ? parts.filter((part) => part !== slot) : [...parts, slot] } })
  }

  return (
    <section className="mav-card">
      <SectionTitle icon="hall">Où travailler</SectionTitle>
      <div className="mav-two">
        {catalog.halls.map((hall) => {
          const free = hallFree(catalog, hall.id, choices)
          return (
            <label key={hall.id} className="mav-opt">
              <input type="radio" name="hall" checked={choices.hall === hall.id} disabled={!free} onChange={() => update({ hall: hall.id })} />
              <span className="mav-opt-b">
                <b>{hall.name}</b>
                <small>{free ? hall.detail : 'Occupée à vos dates'}</small>
              </span>
            </label>
          )
        })}
      </div>
      <Notes>
        <li><Glyph name="cup" /><span><b>Café, thé et tisanes en libre-service</b>, avec le matériel pour les préparer</span></li>
        <li><Glyph name="screen" /><span><b>À votre disposition :</b> écran, vidéoprojecteur, flipchart et connexion WiFi</span></li>
      </Notes>
      {formula.nights > 0 && (
        <>
          <p className="mav-lab is-spaced">Quand ?</p>
          <div className="mav-pills">
            {Object.entries(offeredSlots(formula)).flatMap(([day, slots]) =>
              slots.map((slot) => {
                const name = slot === 'soir' ? 'soirée' : day === '0' ? "fin d'après-midi" : 'journée'
                const when = choices.arrival ? shortDay(addDays(choices.arrival, Number(day))) : `Jour ${Number(day) + 1}`
                return (
                  <Pill key={`${day}-${slot}`} on={(choices.slots[day] ?? []).includes(slot)} onClick={() => toggle(day, slot)}>
                    {when} · {name}
                  </Pill>
                )
              }),
            )}
          </div>
          <p className="mav-hint">Préremplis selon votre formule : touchez une pastille pour l'enlever.</p>
        </>
      )}
    </section>
  )
}

function Activities({ catalog, choices, update }: Part) {
  const formula = findFormula(catalog, choices.formula)
  const { donkeys, tour, disc } = catalog.experiences
  if (!donkeys && !tour && !disc) return null
  const mornings = Array.from({ length: formula.nights }, (_, index) => index + 1)

  return (
    <section className="mav-card">
      <SectionTitle
        icon="leaf"
        aside={<a className="mav-sec-a" href="https://www.les4sources.be/catalogue" target="_blank" rel="noopener">Voir le catalogue ↗</a>}
      >
        Des activités entre collègues
      </SectionTitle>
      <p className="mav-hint is-lead">Facultatif. Cochez ce qui vous tente, nous calons l'horaire avec vous.</p>
      <div className="mav-stack">
        {donkeys && (
          <Activity
            title={donkeys.name} detail="2h · uniquement le matin, de 10h à 12h · bottes ou bottines fermées"
            price={donkeys.priceCents} minimum={donkeys.minimumCents} on={choices.donkeys} onToggle={(on) => update({ donkeys: on })}
          >
            <div className="mav-two">
              <div>
                <span className="mav-lab is-small">Quel matin ?</span>
                {formula.nights === 0 ? (
                  <p className="mav-only">{choices.arrival ? longDay(choices.arrival) : 'Le jour de votre venue'}, 10h-12h</p>
                ) : (
                  <div className="mav-pills">
                    {mornings.map((day) => (
                      <Pill key={day} on={choices.donkeysDay === day} onClick={() => update({ donkeysDay: day })}>
                        {choices.arrival ? longDay(addDays(choices.arrival, day)) : `Jour ${day + 1}`}, 10h-12h
                      </Pill>
                    ))}
                  </div>
                )}
              </div>
              <div>
                <Counter label="Pour combien de personnes ?" value={choices.donkeysPeople} min={1} max={donkeys.max} onChange={(count) => update({ donkeysPeople: count })} />
                <p className="mav-hint">{donkeys.max} personnes maximum par rencontre.</p>
              </div>
            </div>
            {formula.nights > 0 && <p className="mav-hint">Pas de rencontre le jour de votre arrivée : vous arrivez à 16h.</p>}
          </Activity>
        )}
        {tour && (
          <Activity
            title={tour.name} detail="2h · avec un membre du collectif"
            price={tour.priceCents} minimum={tour.minimumCents} on={choices.tour} onToggle={(on) => update({ tour: on })}
          />
        )}
        {disc && (
          <Activity
            title={disc.name} detail="2h · initiation par un membre du collectif, suivie d'un parcours libre"
            price={disc.priceCents} minimum={disc.minimumCents} on={choices.disc} onToggle={(on) => update({ disc: on })}
          >
            <Counter label="Pour combien de personnes ?" value={choices.discPeople} min={1} max={disc.max} onChange={(count) => update({ discPeople: count })} />
            <p className="mav-hint">
              {[
                `${disc.max} personnes maximum`,
                disc.minimumCents > 0 && `forfait minimum de ${euros(disc.minimumCents)}`,
                disc.cautionCents && `caution de ${euros(disc.cautionCents)}`,
              ].filter(Boolean).join(' · ')}
            </p>
          </Activity>
        )}
      </div>
    </section>
  )
}

function Activity({
  title, detail, price, minimum, on, onToggle, children,
}: {
  title: string
  detail: string
  price: number
  minimum: number
  on: boolean
  onToggle: (on: boolean) => void
  children?: ReactNode
}) {
  return (
    <div className={`mav-opt is-col${on ? ' is-on' : ''}`}>
      <label className="mav-opt-l">
        <input type="checkbox" checked={on} onChange={(event) => onToggle(event.target.checked)} />
        <span className="mav-opt-b">
          <b>{title}</b>
          <small>{detail}</small>
        </span>
        {(price > 0 || minimum > 0) && <b className="mav-price">{price > 0 ? `${euros(price)} / pers.` : euros(minimum)}</b>}
      </label>
      {on && children && <div className="mav-opt-x">{children}</div>}
    </div>
  )
}

// Visible seulement quand l'offre de repas est ouverte au grand public.
function Meals({ catalog, choices, update }: Part) {
  const toggle = (id: string) =>
    update({ meals: choices.meals.includes(id) ? choices.meals.filter((meal) => meal !== id) : [...choices.meals, id] })

  return (
    <section className="mav-card">
      <SectionTitle icon="utensils">Repas</SectionTitle>
      <p className="mav-hint is-lead">Facultatif et hors total : nous vous recontactons avec le menu et le prix.</p>
      <div className="mav-pills">
        {catalog.meals.map((meal) => (
          <Pill key={meal.id} on={choices.meals.includes(meal.id)} onClick={() => toggle(meal.id)}>{meal.label}</Pill>
        ))}
      </div>
    </section>
  )
}

// « 95 € » plutôt que « 95,00 € » sur les cartes.
const euros = (cents: number) => formatCents(cents).replace(/,00(?=\s)/, '')
