import type { ReactNode } from 'react'

import entrance from '../../images/retreats/entree-des-gites.avif'
import largeHall from '../../images/retreats/grande-salle.avif'
import smallHall from '../../images/retreats/petite-salle.avif'
import { formatCents } from '../../utils/money'
import { findFormula, fits, hallFree, placeFree } from './choices'
import { addDays, longDay } from './dates'
import { Budget, Counter, Glyph, Pill, Programme, SectionTitle } from './parts'
import { stayLine } from './program'
import type { Activity as ActivityOffer, Catalog, Estimate, StayChoices } from './types'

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

// Les photos des salles ; « Les 2 salles » montre les deux.
const HALL_PHOTOS: Record<string, string[]> = {
  petite_salle: [smallHall],
  grande_salle: [largeHall],
  deux_salles: [smallHall, largeHall],
}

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
  const { arrival } = choices
  const tinyFree = catalog.tiny && (!arrival || placeFree(catalog.tiny, arrival, nights))

  return (
    <section className="mav-card">
      <img className="mav-banner" src={entrance} width={1300} height={560} alt="L'entrée des gîtes, dans la façade en pierre de l'ancienne ferme" />
      <SectionTitle icon="house">Où dormir</SectionTitle>
      <p className="mav-hint is-lead">Nous vous proposons le gîte adapté à votre groupe. Vous pouvez en choisir un autre.</p>
      <div className="mav-three">
        {catalog.lodgings.map((lodging) => {
          const small = !fits(lodging, choices.sleepers)
          const taken = !small && arrival !== null && !placeFree(lodging, arrival, nights)
          const chosen = choices.lodgingId === lodging.id
          return (
            <label key={lodging.id} className="mav-opt is-col">
              <span className="mav-opt-r">
                <input
                  type="radio" name="lodging" checked={chosen} disabled={small || taken}
                  onChange={() => update({ lodgingId: lodging.id })}
                />
                <b>{lodging.name}</b>
              </span>
              <small>{lodging.detail}</small>
              {small && <small>Trop petit pour {choices.sleepers}</small>}
              {taken && <small>Complet à vos dates</small>}
              {arrival && !small && !taken && (chosen ? <span className="mav-tag">Libre à vos dates</span> : <small>Libre à vos dates</small>)}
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
              {tinyFree ? 'Facultatif. Sans la tiny house, cette personne dort au gîte avec le groupe.' : 'Cette personne dort au gîte avec le groupe.'}
            </small>
          </span>
          <b className="mav-price">{tinyFree ? `${euros(catalog.tiny.nightCents)} / nuit` : 'Indisponible à vos dates'}</b>
        </label>
      )}
    </section>
  )
}

function Work({ catalog, choices, update }: Part) {
  const { nights } = findFormula(catalog, choices.formula)

  return (
    <section className="mav-card">
      <SectionTitle icon="hall">Où travailler</SectionTitle>
      <div className="mav-three">
        {catalog.halls.map((hall) => {
          const free = hallFree(catalog, hall.id, choices)
          return (
            <label key={hall.id} className="mav-opt is-col has-photo">
              {/* Le nom de la salle suit : l'image n'a rien à ajouter au lecteur d'écran. */}
              <span className="mav-photo">
                {(HALL_PHOTOS[hall.id] ?? []).map((photo) => <img key={photo} src={photo} width={640} height={400} alt="" />)}
              </span>
              <span className="mav-opt-r">
                <input type="radio" name="hall" checked={choices.hall === hall.id} disabled={!free} onChange={() => update({ hall: hall.id })} />
                <b>{hall.name}</b>
              </span>
              <small>{free ? hall.detail : 'Occupée à vos dates'}</small>
            </label>
          )
        })}
      </div>
      <Notes>
        {nights > 0 && <li><Glyph name="check" /><span><b>À vous</b> du début à la fin de votre séjour</span></li>}
        <li><Glyph name="cup" /><span><b>Café, thé et tisanes en libre-service</b>, avec le matériel pour les préparer</span></li>
        <li><Glyph name="screen" /><span><b>À votre disposition :</b> écran, vidéoprojecteur, flipchart et connexion WiFi</span></li>
      </Notes>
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
      <SectionTitle icon="leaf">Des activités entre collègues</SectionTitle>
      <p className="mav-hint is-lead">Facultatif. Cochez ce qui vous tente, nous calons l'horaire avec vous.</p>
      <div className="mav-stack">
        {donkeys && (
          <Activity
            title={donkeys.name} detail="2h · uniquement le matin, de 10h à 12h · bottes ou bottines fermées"
            price={rate(donkeys)} on={choices.donkeys} onToggle={(on) => update({ donkeys: on })}
          >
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
            {formula.nights > 0 && <p className="mav-hint">Pas de rencontre le jour de votre arrivée : vous arrivez à 16h.</p>}
          </Activity>
        )}
        {tour && (
          <Activity
            title={tour.name} detail="2h · avec un membre du collectif"
            price={rate(tour)} on={choices.tour} onToggle={(on) => update({ tour: on })}
          />
        )}
        {disc && (
          <Activity
            title={disc.name} detail="2h · initiation par un membre du collectif, suivie d'un parcours libre"
            price={rate(disc)} on={choices.disc} onToggle={(on) => update({ disc: on })}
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

// « 120 € », « 10 € / pers. », ou les deux : une activité peut avoir un prix fixe (les ânes), un prix par personne, ou rien.
export function rate({ fixedCents, priceCents, minimumCents }: ActivityOffer): string | null {
  const parts = [fixedCents > 0 && euros(fixedCents), priceCents > 0 && `${euros(priceCents)} / pers.`].filter(Boolean)
  if (parts.length > 0) return parts.join(' + ')
  return minimumCents > 0 ? euros(minimumCents) : null
}

export function Activity({
  title, detail, price, on, onToggle, children,
}: {
  title: string
  detail: string
  price: string | null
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
        {price && <b className="mav-price">{price}</b>}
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
export const euros = (cents: number) => formatCents(cents).replace(/,00(?=\s)/, '')
