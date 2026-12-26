import { addDays, hour, longDay } from '../retreats/dates'
import { monthsText, type ProgramDay, type ProgramItem } from '../retreats/program'
import { endsAt, findFormula, fridayArrival, fullPackage, nightsOf } from './choices'
import type { Catalog, StayChoices } from './types'

export const persons = (count: number) => `${count} ${count > 1 ? 'personnes' : 'personne'}`
export const nightsText = (count: number) => `${count} ${count > 1 ? 'nuits' : 'nuit'}`

// « Le week-end », ou « Une autre durée, 3 nuits » quand elle se choisit.
export function durationText(catalog: Catalog, choices: StayChoices): string {
  const formula = findFormula(catalog, choices.formula)
  return formula.nights === null ? `Un séjour de ${nightsText(choices.nights)}` : formula.title
}

// Le déroulé jour par jour. Les jours identiques qui se suivent sont réunis :
// une semaine tient en trois blocs.
export function buildProgram(choices: StayChoices, catalog: Catalog): ProgramDay[] {
  const nights = nightsOf(catalog, choices)
  const overnight = nights > 0
  const friday = fridayArrival(catalog, choices)
  const ends = endsAt(catalog, choices)
  const kitchen = choices.kitchen || fullPackage(catalog, choices)
  const hall = [catalog.halls.find((candidate) => candidate.id === choices.hall)?.name ?? '', kitchen && 'cuisine pro'].filter(Boolean).join(' + ')
  const lodging = catalog.lodgings.find((candidate) => candidate.id === choices.lodgingId)?.name
  const beds = [lodging, choices.tiny && 'tiny house', choices.campers > 0 && `tentes pour ${persons(choices.campers)}`].filter(Boolean).join(', ')

  const days = Array.from({ length: nights + 1 }, (_, rank): ProgramDay => {
    const first = rank === 0
    const last = rank === nights
    const evening = friday ? rank < 2 || (choices.evenings && !last) : choices.evenings && (!last || !overnight)
    const items: ProgramItem[] = []

    const work = (time: string) =>
      items.push({ time, kind: 'work', title: hall, detail: evening ? 'Journée et soirée' : 'Café, thé et tisanes en libre-service' })
    if (first && friday) {
      items.push({ time: '16h', kind: 'stay', title: 'Arrivée', detail: beds })
      items.push({ time: '18h', kind: 'work', title: hall, detail: 'Pour la première soirée' })
    } else if (first && overnight) {
      work('8h')
      items.push({ time: '16h', kind: 'stay', title: 'Arrivée au gîte', detail: beds })
    } else {
      work(first ? '8h' : 'Journée')
    }
    if (choices.donkeys && catalog.experiences.donkeys && choices.donkeysDay === rank) {
      items.push({
        time: '10h-12h', kind: 'activity', title: catalog.experiences.donkeys.name,
        detail: `${persons(Math.min(choices.people, catalog.experiences.donkeys.max))} · bottes conseillées`,
      })
    }
    if (!last) return { rank, date: choices.arrival && addDays(choices.arrival, rank), items }

    if (choices.tour && catalog.experiences.tour) items.push({ time: 'À caler', kind: 'activity', title: 'Tour à la découverte du projet', detail: '2h' })
    if (choices.disc && catalog.experiences.disc) {
      items.push({ time: 'À caler', kind: 'activity', title: catalog.experiences.disc.name, detail: `2h · ${persons(choices.discPeople)}` })
    }
    if (overnight && ends === '17:00') items.push({ time: '11h', kind: 'stay', title: 'Gîte à libérer', detail: `La salle reste à toi jusqu'à 17h` })
    items.push({ time: hour(ends), kind: 'stay', title: overnight ? 'Départ' : choices.evenings ? 'Fin de la soirée' : 'Fin de la journée' })
    return { rank, date: choices.arrival && addDays(choices.arrival, rank), items }
  })

  return days.reduce<ProgramDay[]>((blocks, day) => {
    const previous = blocks[blocks.length - 1]
    if (previous && JSON.stringify(previous.items) === JSON.stringify(day.items)) previous.lastRank = day.rank
    else blocks.push(day)
    return blocks
  }, [])
}

// « Le week-end · du vendredi 12 mars, 16h au dimanche 14 mars, 18h · 15 personnes »
export function stayLine(choices: StayChoices, catalog: Catalog): string {
  const starts = findFormula(catalog, choices.formula).starts
  const nights = nightsOf(catalog, choices)
  const ends = hour(endsAt(catalog, choices))
  let when = `en ${monthsText(choices.months)}, dates à convenir`
  if (choices.arrival && nights === 0) when = `${longDay(choices.arrival)}, de ${hour(starts)} à ${ends}`
  else if (choices.arrival) when = `du ${longDay(choices.arrival)}, ${hour(starts)} au ${longDay(addDays(choices.arrival, nights))}, ${ends}`
  return [durationText(catalog, choices), when, persons(choices.people)].join(' · ')
}
