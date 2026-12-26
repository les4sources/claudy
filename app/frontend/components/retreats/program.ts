import { findFormula, hallSlots } from './choices'
import { addDays, capitalize, hour, longDay, monthName } from './dates'
import type { Catalog, StayChoices } from './types'

export type ProgramItem = { time: string; title: string; detail?: string; kind: 'stay' | 'work' | 'activity' }
// `lastRank` : plusieurs jours identiques qui se suivent, réunis en un.
export type ProgramDay = { rank: number; lastRank?: number; date: string | null; items: ProgramItem[] }

const persons = (count: number) => `${count} ${count > 1 ? 'personnes' : 'personne'}`

// Le déroulé jour par jour, tiré des choix. Les activités sans heure (« À
// caler ») vont au dernier jour, avant le départ : l'horaire se fixe avec nous.
export function buildProgram(choices: StayChoices, catalog: Catalog): ProgramDay[] {
  const formula = findFormula(catalog, choices.formula)
  const hall = catalog.halls.find((candidate) => candidate.id === choices.hall)?.name ?? ''
  const lodging = catalog.lodgings.find((candidate) => candidate.id === choices.lodgingId)?.name
  const overnight = formula.nights > 0

  return Array.from({ length: formula.nights + 1 }, (_, rank) => {
    const first = rank === 0
    const last = rank === formula.nights
    const parts = hallSlots(formula)[rank] ?? []
    const day = parts.includes('jour')
    const evening = parts.includes('soir')
    const items: ProgramItem[] = []

    if (first) {
      items.push({
        time: hour(formula.starts), kind: 'stay',
        title: overnight ? 'Arrivée' : 'Accueil', detail: overnight && lodging ? `Installation à ${lodging}` : undefined,
      })
    }
    if (day || evening) {
      const late = first && overnight
      const moments = [day && (late ? 'fin d’après-midi' : 'journée'), evening && 'soirée'].filter(Boolean).join(' et ')
      items.push({
        time: late ? 'Puis' : day ? 'Journée' : 'Soir', kind: 'work', title: hall,
        detail: late || evening ? capitalize(moments) : 'Café, thé et tisanes en libre-service',
      })
    }
    if (choices.donkeys && catalog.experiences.donkeys && choices.donkeysDay === rank) {
      items.push({
        time: '10h-12h', kind: 'activity', title: catalog.experiences.donkeys.name,
        detail: `${persons(choices.people)} · bottes conseillées`,
      })
    }
    if (last) {
      if (choices.tour && catalog.experiences.tour) {
        items.push({ time: 'À caler', kind: 'activity', title: 'Tour à la découverte du projet', detail: '2h' })
      }
      if (choices.disc && catalog.experiences.disc) {
        items.push({ time: 'À caler', kind: 'activity', title: catalog.experiences.disc.name, detail: `2h · ${persons(choices.discPeople)}` })
      }
      items.push({ time: hour(formula.ends), kind: 'stay', title: overnight ? 'Départ' : 'Fin de la journée' })
    } else {
      items.push({ time: 'Soir', kind: 'stay', title: 'Nuit sur place', detail: 'Draps de lit inclus' })
    }
    return { rank, date: choices.arrival ? addDays(choices.arrival, rank) : null, items }
  })
}

export function monthsText(months: string[]): string {
  const names = [...months].sort().map(monthName)
  return names.length > 1 ? `${names.slice(0, -1).join(', ')} ou ${names[names.length - 1]}` : (names[0] ?? '')
}

// « Le 24h résidentiel · du mercredi 10 mars, 16h au jeudi 11 mars, 17h · 14 personnes »
export function stayLine(choices: StayChoices, catalog: Catalog): string {
  const formula = findFormula(catalog, choices.formula)
  let when = `en ${monthsText(choices.months)}, dates à convenir`
  if (choices.arrival && formula.nights === 0) {
    when = `${longDay(choices.arrival)}, de ${hour(formula.starts)} à ${hour(formula.ends)}`
  } else if (choices.arrival) {
    const departure = addDays(choices.arrival, formula.nights)
    when = `du ${longDay(choices.arrival)}, ${hour(formula.starts)} au ${longDay(departure)}, ${hour(formula.ends)}`
  }
  return [formula.title, when, persons(choices.people)].join(' · ')
}
