import type { ReactNode } from 'react'

import entrance from '../../images/retreats/entree-des-gites.avif'
import largeHall from '../../images/retreats/grande-salle.avif'
import smallHall from '../../images/retreats/petite-salle.avif'
import { formatCents } from '../../utils/money'
import { fits, placeFree } from '../retreats/choices'
import { addDays, longDay } from '../retreats/dates'
import { Activity, euros, rate } from '../retreats/StepProgram'
import { Budget, Counter, Glyph, Pill, SectionTitle, Timeline } from '../retreats/parts'
import { fridayArrival, fullPackage, hallFits, hallFree, kitchenFree, kitchenFromEvening, lodgingGuests, nightsOf, tinyFree } from './choices'
import { buildProgram, durationText, persons, stayLine } from './program'
import type { Catalog, StayChoices, WorkshopEstimate } from './types'

type Props = {
  catalog: Catalog
  choices: StayChoices
  update: (patch: Partial<StayChoices>) => void
  estimate: WorkshopEstimate | null
  estimateState: 'loading' | 'ready' | 'failed'
  onNext: () => void
  onBack: () => void
}

type Part = Pick<Props, 'catalog' | 'choices' | 'update'>

const HALL_PHOTOS: Record<string, string[]> = {
  petite_salle: [smallHall],
  grande_salle: [largeHall],
  deux_salles: [smallHall, largeHall],
}

// Étape 2 : le gîte, la salle, l'intendance, les activités, et le prix.
export function StepPlace({ catalog, choices, update, estimate, estimateState, onNext, onBack }: Props) {
  const nights = nightsOf(catalog, choices)
  const part = { catalog, choices, update }
  const offer = estimateState === 'ready' ? estimate?.fullPackage : null

  return (
    <>
      <h1 className="mav-f mav-h1">Le lieu, à ta façon</h1>
      <p className="mav-intro">{stayLine(choices, catalog)}</p>
      <div className="mav-cols">
        <div className="mav-main">
          {nights > 0 && <Sleep {...part} />}
          <Practice {...part} />
          <Catering {...part} />
          <Activities {...part} />
        </div>
        <aside className="mav-card mav-aside" aria-labelledby="recap">
          <h2 id="recap" className="mav-f">Récapitulatif</h2>
          <p className="mav-aside-s">{durationText(catalog, choices)} · {persons(choices.people)}</p>
          <Timeline days={buildProgram(choices, catalog)} />
          <div className={`mav-box${estimateState === 'loading' ? ' is-stale' : ''}`} aria-live="polite">
            {estimate && estimateState !== 'failed' ? (
              <>
                <Budget estimate={estimate} />
                {choices.mode === 'flexible' && <p className="mav-box-n">Estimation, le temps de fixer tes dates.</p>}
                <p className="mav-box-n">Acompte à la confirmation : {formatCents(estimate.depositCents)}, soit 50 % du total hors activités</p>
                {estimate.cautionCents > 0 && <p className="mav-box-n">Caution disc-golf : {formatCents(estimate.cautionCents)}, hors total</p>}
              </>
            ) : (
              <p className="mav-box-n">
                {estimateState === 'failed' ? "Le prix n'a pas pu être calculé. Vérifie ta connexion ; tu peux continuer." : 'Calcul du prix…'}
              </p>
            )}
          </div>
          {offer && (
            <div className="mav-offer" role="note">
              <b>Moins cher avec La totale</b>
              <p>Le Grand-Duc, les 2 salles et la cuisine pro : {formatCents(offer.totalCents)} au total, soit {formatCents(offer.savingCents)} de moins.</p>
              <button type="button" className="mav-btn is-second" onClick={() => update({ hall: 'deux_salles', kitchen: true })}>Passer à La totale</button>
            </div>
          )}
          <button type="button" className="mav-btn is-wide" onClick={onNext}>
            Continuer vers mes coordonnées <span aria-hidden="true">→</span>
          </button>
          <button type="button" className="mav-link is-center" onClick={onBack}>← Modifier durée, dates ou groupe</button>
        </aside>
      </div>
    </>
  )
}

function Notes({ children }: { children: ReactNode }) {
  return <ul className="mav-notes">{children}</ul>
}

function Sleep({ catalog, choices, update }: Part) {
  const nights = nightsOf(catalog, choices)
  const { arrival } = choices
  const guests = lodgingGuests(catalog, choices)
  const tinyOpen = tinyFree(catalog, choices)
  const { linenSingleCents, linenDoubleCents, campingCents } = catalog.prices

  return (
    <section className="mav-card">
      <img className="mav-banner" src={entrance} width={1300} height={560} alt="L'entrée des gîtes, dans la façade en pierre de l'ancienne ferme" />
      <SectionTitle icon="house">Où dormir</SectionTitle>
      <p className="mav-hint is-lead">Nous te proposons le gîte adapté à ton groupe. Tu peux en choisir un autre.</p>
      <div className="mav-three">
        {catalog.lodgings.map((lodging) => {
          const small = !fits(lodging, guests)
          const taken = !small && arrival !== null && !placeFree(lodging, arrival, nights)
          const chosen = choices.lodgingId === lodging.id
          return (
            <label key={lodging.id} className="mav-opt is-col">
              <span className="mav-opt-r">
                <input type="radio" name="lodging" checked={chosen} disabled={small || taken} onChange={() => update({ lodgingId: lodging.id })} />
                <b>{lodging.name}</b>
              </span>
              <small>{lodging.detail}</small>
              {small && <small>Trop petit pour {guests}</small>}
              {taken && <small>Complet à tes dates</small>}
              {arrival && !small && !taken && (chosen ? <span className="mav-tag">Libre à tes dates</span> : <small>Libre à tes dates</small>)}
            </label>
          )
        })}
      </div>
      {catalog.tiny && (
        <label className="mav-opt mav-spaced">
          <input type="checkbox" checked={choices.tiny} disabled={!tinyOpen} onChange={(event) => update({ tiny: event.target.checked })} />
          <span className="mav-opt-b">
            <b>La tiny house, pour l'animation</b>
            <small>Un logement insolite avec un lit double. Facultatif : sinon, l'animation dort avec le groupe.</small>
          </span>
          <b className="mav-price">{tinyOpen ? `${euros(catalog.tiny.nightCents)} / nuit` : 'Indisponible à tes dates'}</b>
        </label>
      )}
      <Notes>
        <li><Glyph name="bag" /><span><b>À apporter :</b> {choices.linen ? '' : 'draps de lit, '}essuies de bain et de vaisselle, savon biodégradable</span></li>
        {choices.campers > 0 && (
          <li><Glyph name="check" /><span><b>Tentes :</b> {euros(campingCents)} par personne et par nuit, sanitaires compris</span></li>
        )}
      </Notes>
      <label className="mav-check">
        <input type="checkbox" checked={choices.linen} onChange={(event) => update({ linen: event.target.checked })} />
        Je souhaite des draps sur place ({euros(linenSingleCents)} par lit simple)
      </label>
      {choices.linen && (
        <div className="mav-two">
          <Counter label="Lits simples" unit="Un lit" value={choices.linenSingle} min={0} max={choices.sleepers} onChange={(linenSingle) => update({ linenSingle })} />
          <Counter label={`Lits doubles (${euros(linenDoubleCents)} par lit)`} unit="Un lit" value={choices.linenDouble} min={0} max={choices.sleepers} onChange={(linenDouble) => update({ linenDouble })} />
        </div>
      )}
    </section>
  )
}

function Practice({ catalog, choices, update }: Part) {
  const nights = nightsOf(catalog, choices)
  const toggle = (setup: string) =>
    update({ setups: choices.setups.includes(setup) ? choices.setups.filter((chosen) => chosen !== setup) : [...choices.setups, setup] })

  return (
    <section className="mav-card">
      <SectionTitle icon="hall">Où pratiquer</SectionTitle>
      <div className="mav-three">
        {catalog.halls.map((hall) => {
          const small = !hallFits(hall, choices.people)
          const free = hallFree(catalog, hall, choices)
          return (
            <label key={hall.id} className="mav-opt is-col has-photo">
              <span className="mav-photo">
                {(HALL_PHOTOS[hall.id] ?? []).map((photo) => <img key={photo} src={photo} width={640} height={400} alt="" />)}
              </span>
              <span className="mav-opt-r">
                <input type="radio" name="hall" checked={choices.hall === hall.id} disabled={small || !free} onChange={() => update({ hall: hall.id })} />
                <b>{hall.name}</b>
              </span>
              <small>{small ? `Trop petite pour ${choices.people}` : free ? hall.detail : 'Occupée à tes dates'}</small>
            </label>
          )
        })}
      </div>
      {!fridayArrival(catalog, choices) && (
        <label className="mav-check">
          <input type="checkbox" checked={choices.evenings} onChange={(event) => update({ evenings: event.target.checked })} />
          {nights > 0 ? 'Nous utilisons aussi la salle en soirée, jusqu’à 23h' : 'Nous prolongeons en soirée, jusqu’à 23h'}
        </label>
      )}
      <div className="mav-spaced">
        <span className="mav-lab">Comment l'installer ?</span>
        <div className="mav-pills" role="group" aria-label="Comment installer la salle">
          {catalog.setups.map((setup) => (
            <Pill key={setup} on={choices.setups.includes(setup)} onClick={() => toggle(setup)}>{setup}</Pill>
          ))}
        </div>
      </div>
      <Notes>
        {nights > 0 && (
          <li>
            <Glyph name="check" />
            <span><b>À toi</b> du premier au dernier jour{fridayArrival(catalog, choices) && ', soirées du vendredi et du samedi comprises'}</span>
          </li>
        )}
        <li><Glyph name="cup" /><span><b>Café, thé et tisanes en libre-service</b>, avec le matériel pour les préparer</span></li>
        <li><Glyph name="bag" /><span><b>Tapis et coussins :</b> chacun·e apporte les siens</span></li>
      </Notes>
    </section>
  )
}

function Catering({ catalog, choices, update }: Part) {
  const free = kitchenFree(catalog, choices)
  const included = fullPackage(catalog, choices)

  return (
    <section className="mav-card">
      <SectionTitle icon="utensils">Qui prépare les repas ?</SectionTitle>
      <div className="mav-pills" role="group" aria-label="Qui prépare les repas">
        {catalog.catering.map(({ id, label }) => (
          <Pill key={id} on={choices.catering === id} onClick={() => update({ catering: choices.catering === id ? '' : id })}>{label}</Pill>
        ))}
      </div>
      <label className="mav-opt mav-spaced">
        <input
          type="checkbox" checked={included || (free && choices.kitchen)} disabled={!free || included}
          onChange={(event) => update({ kitchen: event.target.checked })}
        />
        <span className="mav-opt-b">
          <b>La cuisine professionnelle</b>
          <small>Matériel horeca, four au gaz, frigo, lave-vaisselle à cycle court et monte-plats vers la Grande Salle.</small>
          {!free && <small>Occupée à tes dates</small>}
          {free && kitchenFromEvening(catalog, choices) && <small><b>À toi dès 18h le vendredi</b>, elle est occupée en journée</small>}
          {included && <small><b>Comprise dans La totale</b>, avec Le Grand-Duc et les 2 salles</small>}
        </span>
      </label>
    </section>
  )
}

function Activities({ catalog, choices, update }: Part) {
  const nights = nightsOf(catalog, choices)
  const { donkeys, tour, disc } = catalog.experiences
  if (!donkeys && !tour && !disc) return null
  const mornings = Array.from({ length: nights }, (_, index) => index + 1)

  return (
    <section className="mav-card">
      <SectionTitle icon="leaf">Un temps hors programme</SectionTitle>
      <p className="mav-hint is-lead">Facultatif. Coche ce qui te tente, nous calons l'horaire avec toi.</p>
      <div className="mav-stack">
        {donkeys && (
          <Activity
            title={donkeys.name} detail="2h · uniquement le matin, de 10h à 12h · bottes ou bottines fermées"
            price={rate(donkeys)} on={choices.donkeys} onToggle={(on) => update({ donkeys: on })}
          >
            <span className="mav-lab is-small">Quel matin ?</span>
            {nights === 0 ? (
              <p className="mav-only">{choices.arrival ? longDay(choices.arrival) : 'Le jour de ta venue'}, 10h-12h</p>
            ) : (
              <div className="mav-pills">
                {mornings.map((day) => (
                  <Pill key={day} on={choices.donkeysDay === day} onClick={() => update({ donkeysDay: day })}>
                    {choices.arrival ? longDay(addDays(choices.arrival, day)) : `Jour ${day + 1}`}, 10h-12h
                  </Pill>
                ))}
              </div>
            )}
            {choices.people > donkeys.max && <p className="mav-hint">Pour {donkeys.max} personnes à la fois au maximum.</p>}
          </Activity>
        )}
        {tour && (
          <Activity title={tour.name} detail="2h · avec un membre du collectif" price={rate(tour)} on={choices.tour} onToggle={(on) => update({ tour: on })} />
        )}
        {disc && (
          <Activity
            title={disc.name} detail="2h · initiation par un membre du collectif, suivie d'un parcours libre"
            price={rate(disc)} on={choices.disc} onToggle={(on) => update({ disc: on })}
          >
            <Counter
              label="Pour combien de personnes ?" value={choices.discPeople} min={1} max={Math.min(disc.max, choices.people)}
              onChange={(count) => update({ discPeople: count })}
            />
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
