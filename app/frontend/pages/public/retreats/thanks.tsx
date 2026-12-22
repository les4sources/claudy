import { useEffect } from 'react'

import { clearSaved } from '../../../components/retreats/api'
import { findFormula, initialChoices, offeredSlots } from '../../../components/retreats/choices'
import { addDays, capitalize, hour, longDay } from '../../../components/retreats/dates'
import { Budget, Glyph, Programme } from '../../../components/retreats/parts'
import { monthsText } from '../../../components/retreats/program'
import type { Catalog, Estimate, StayChoices } from '../../../components/retreats/types'
import { formatCents } from '../../../utils/money'

type Props = {
  catalog: Catalog
  choices: Partial<StayChoices>
  estimate: Estimate
  firstName: string
  email: string
  billingName: string | null
}

export default function RetreatThanks({ catalog, choices: sent, estimate, firstName, email, billingName }: Props) {
  useEffect(clearSaved, [])

  const formula = findFormula(catalog, sent.formula ?? '')
  // Ce qui a été envoyé, tel quel : jamais recalé sur les disponibilités, où
  // ce séjour occupe maintenant ses propres dates.
  const choices: StayChoices = { ...initialChoices(catalog), slots: offeredSlots(formula), ...sent }
  const { arrival, people, sleepers, margin } = choices
  const overnight = formula.nights > 0
  const departure = arrival && addDays(arrival, formula.nights)
  const day = (date: string | null) => (date ? capitalize(longDay(date)) : 'À convenir')
  const sleeping = !overnight ? 'en journée' : sleepers === people ? 'toutes dorment sur place' : `dont ${sleepers} sur place la nuit`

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
          Votre demande est bien envoyée. Malau vous confirme votre réservation sous 72h ouvrées. Vous recevez aussi un e-mail à {email} avec
          le récapitulatif.
        </p>
        <section className="mav-sheet" aria-label="Récapitulatif de votre demande">
          <header>
            <h2>{formula.title}</h2>
            <div className="mav-three">
              <div><small>Arrivée</small><b>{day(arrival)}</b><small>à {hour(formula.starts)}</small></div>
              <div><small>Départ</small><b>{day(departure)}</b><small>à {hour(formula.ends)}</small></div>
              <div><small>Groupe</small><b>{people} {people > 1 ? 'personnes' : 'personne'}</b><small>{sleeping}</small></div>
            </div>
          </header>
          <div className="mav-sheet-b">
            <div>
              <h3 className="mav-f">Votre programme</h3>
              <Programme choices={choices} catalog={catalog} />
            </div>
            <div>
              <h3 className="mav-f">Votre budget</h3>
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
          Dans le rush ? Appelez Malau au <a href="tel:+32490467710"><b>+32 (0)490 46 77 10</b></a> pour savoir quand elle pourra traiter votre
          demande.
        </p>
        <a href="https://www.les4sources.be/sejours/mises-au-vert">← Retour au site des 4 Sources</a>
      </div>
    </main>
  )
}
