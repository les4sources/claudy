import { useEffect } from 'react'

import { addDays, capitalize, hour, longDay } from '../../../components/retreats/dates'
import { Budget, Glyph, Timeline } from '../../../components/retreats/parts'
import { monthsText } from '../../../components/retreats/program'
import type { Estimate } from '../../../components/retreats/types'
import { storage } from '../../../components/workshops/api'
import { endsAt, findFormula, initialChoices, lodgingGuests, nightsOf, tinyGuests } from '../../../components/workshops/choices'
import { buildProgram, durationText, persons } from '../../../components/workshops/program'
import type { Catalog, StayChoices } from '../../../components/workshops/types'
import { formatCents } from '../../../utils/money'

type Props = {
  catalog: Catalog
  choices: Partial<StayChoices>
  estimate: Estimate
  firstName: string
  email: string
  billingName: string | null
}

export default function WorkshopThanks({ catalog, choices: sent, estimate, firstName, email, billingName }: Props) {
  useEffect(storage.clear, [])

  // Ce qui a été envoyé, tel quel : jamais recalé sur les disponibilités, où
  // ce séjour occupe maintenant ses propres dates.
  const choices: StayChoices = { ...initialChoices(catalog), ...sent }
  const nights = nightsOf(catalog, choices)
  const { arrival, people, campers, margin } = choices
  const departure = arrival && addDays(arrival, nights)
  const day = (date: string | null) => (date ? capitalize(longDay(date)) : 'À convenir')
  const sleeping = nights === 0 ? 'en journée' : [`${lodgingGuests(catalog, choices)} au gîte`, choices.tiny && `${tinyGuests(catalog, choices)} en tiny house`, campers > 0 && `${campers} sous tente`].filter(Boolean).join(', ')

  const facts: [string, string][] = [['Acompte à la confirmation', formatCents(estimate.depositCents)]]
  if (estimate.cautionCents > 0) facts.push(['Caution disc-golf', `${formatCents(estimate.cautionCents)}, hors total`])
  if (!arrival) facts.push(['Dates', `en ${monthsText(choices.months)}, à convenir`])
  else if (margin > 0) facts.push(['Souplesse sur les dates', `± ${margin} ${margin > 1 ? 'jours' : 'jour'}`])
  if (billingName) facts.push(['Facture au nom de', billingName])

  return (
    <main className="mav is-thanks">
      <div className="mav-card">
        <span className="mav-done"><Glyph name="check" size={28} /></span>
        <h1 className="mav-f mav-h1">Merci {firstName} !</h1>
        <p className="mav-intro">
          Ta demande est bien envoyée. Nous te confirmons ta réservation sous 72h ouvrées. Tu reçois aussi un e-mail à {email} avec
          le récapitulatif.
        </p>
        <section className="mav-sheet" aria-label="Récapitulatif de ta demande">
          <header>
            <h2>{durationText(catalog, choices)}</h2>
            <div className="mav-three">
              <div><small>Arrivée</small><b>{day(arrival)}</b><small>à {hour(findFormula(catalog, choices.formula).starts)}</small></div>
              <div><small>Départ</small><b>{day(departure)}</b><small>à {hour(endsAt(catalog, choices))}</small></div>
              <div><small>Groupe</small><b>{persons(people)}</b><small>{sleeping}</small></div>
            </div>
          </header>
          <div className="mav-sheet-b">
            <div>
              <h3 className="mav-f">Ton programme</h3>
              <Timeline days={buildProgram(choices, catalog)} />
            </div>
            <div>
              <h3 className="mav-f">Ton budget</h3>
              <Budget estimate={estimate} />
            </div>
          </div>
          <dl>
            {facts.map(([term, value]) => (
              <div key={term}><dt>{term}</dt><dd>{value}</dd></div>
            ))}
          </dl>
        </section>
        <p className="mav-rush">
          Dans le rush ? Appelle Malau au <a href="tel:+32490467710"><b>+32 (0)490 46 77 10</b></a> pour savoir quand elle pourra traiter ta
          demande.
        </p>
        <a href="https://www.les4sources.be/organiser-un-stage">← Retour au site des 4 Sources</a>
      </div>
    </main>
  )
}
