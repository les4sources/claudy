import { describe, expect, it } from 'vitest'

import { change, dayState, endsAt, fullPackage, initialChoices, lodgingGuests, settle, tinyGuests } from './choices'
import { buildProgram, stayLine } from './program'
import { testCatalog } from './test_catalog'
import type { StayChoices } from './types'

const catalog = testCatalog()
const start = initialChoices(catalog)
const pick = (patch: Partial<StayChoices>, from = start, within = catalog) => change(from, patch, within)

describe('les jours d’arrivée', () => {
  it('suit la durée choisie', () => {
    // Avril 2027 : vendredi 16, samedi 17, lundi 19.
    expect(dayState(catalog, start, '2027-04-16')).toBe('free')
    expect(dayState(catalog, start, '2027-04-17')).toBe('off')
    expect(dayState(catalog, pick({ formula: 'semaine' }), '2027-04-19')).toBe('free')
    // Trois jours en semaine : départ le jeudi au plus tard.
    const three = pick({ formula: 'trois_jours' })
    expect(['2027-04-19', '2027-04-20', '2027-04-21'].map((day) => dayState(catalog, three, day))).toEqual(['free', 'free', 'off'])
    expect(dayState(catalog, pick({ formula: 'jour' }), '2027-04-17')).toBe('free')
  })

  it('garde le vendredi et le samedi ensemble pour une durée libre', () => {
    const one = pick({ formula: 'libre', nights: 1 })
    expect(['2027-04-15', '2027-04-16', '2027-04-17', '2027-04-18'].map((day) => dayState(catalog, one, day))).toEqual(['free', 'off', 'off', 'free'])
    expect(dayState(catalog, pick({ nights: 3 }, one), '2027-04-15')).toBe('free')
  })

  it('barre un jour quand les gîtes ou les salles sont pris', () => {
    const busy = testCatalog()
    busy.lodgings[1].busy = ['2027-04-17']
    busy.lodgings[2].busy = ['2027-04-17']
    expect(dayState(busy, start, '2027-04-16')).toBe('full')
  })

  it('n’ouvre les tentes que d’avril à octobre', () => {
    const tents = pick({ people: 35, campers: 10 })
    expect(tents.campers).toBe(10)
    expect(dayState(catalog, tents, '2027-02-05')).toBe('off')
    expect(dayState(catalog, tents, '2027-04-16')).toBe('free')
  })
})

describe('les choix qui se suivent', () => {
  it('propose le gîte et la salle à la taille du groupe', () => {
    expect([start.lodgingId, start.hall]).toEqual([2, 'petite_salle'])
    const larger = pick({ people: 30 })
    expect([larger.sleepers, larger.lodgingId, larger.hall]).toEqual([25, 3, 'grande_salle'])
    const back = pick({ people: 12 }, larger)
    expect([back.sleepers, back.lodgingId, back.hall]).toEqual([12, 2, 'petite_salle'])
  })

  it('loge l’animation dans la tiny house, sans changer de gîte tout seul', () => {
    const group = pick({ people: 17, leaders: 2 })
    expect(group.lodgingId).toBe(3)
    const tiny = pick({ tiny: true }, group)
    expect([tiny.lodgingId, tinyGuests(catalog, tiny), lodgingGuests(catalog, tiny)]).toEqual([3, 2, 15])
    expect(pick({ lodgingId: 2 }, tiny).lodgingId).toBe(2)
    expect(pick({ lodgingId: 2 }, group).lodgingId).toBe(3)
    expect(pick({ formula: 'jour' }, tiny).tiny).toBe(false)
  })

  it('décoche la tiny house prise, et reprend un gîte assez grand', () => {
    const busy = testCatalog()
    busy.tiny!.busy = ['2027-04-16']
    const small = pick({ lodgingId: 2 }, pick({ people: 17, leaders: 2, tiny: true }, start, busy), busy)
    expect(small.lodgingId).toBe(2)
    expect(pick({ arrival: '2027-04-16' }, small, busy)).toMatchObject({ arrival: '2027-04-16', tiny: false, lodgingId: 3 })
  })

  it('garde un choix fait à la main', () => {
    const chosen = pick({ lodgingId: 3 })
    expect(pick({ people: 14 }, chosen).lodgingId).toBe(3)
  })

  it('coche la cuisine pour qui cuisine, et la laisse décocher', () => {
    const cooking = pick({ catering: 'autonomie' })
    expect(cooking.kitchen).toBe(true)
    expect(pick({ kitchen: false }, cooking).kitchen).toBe(false)
    expect(pick({ catering: 'traiteur' }).kitchen).toBe(false)
  })

  it('reconnaît La totale', () => {
    expect(fullPackage(catalog, pick({ lodgingId: 3, hall: 'deux_salles' }))).toBe(true)
    expect(fullPackage(catalog, pick({ lodgingId: 3, hall: 'grande_salle' }))).toBe(false)
    expect(fullPackage(catalog, pick({ formula: 'libre', nights: 1, lodgingId: 3, hall: 'deux_salles' }))).toBe(false)
  })

  it('laisse la cuisine dès le vendredi soir quand elle n’est prise qu’en journée', () => {
    const at = (busy: string[], fridayEvenings: string[]) => {
      const within = { ...catalog, kitchen: { busy, fridayEvenings } }
      return fullPackage(within, pick({ arrival: '2027-04-16', lodgingId: 3, hall: 'deux_salles' }, start, within))
    }
    expect(at(['2027-04-16'], ['2027-04-16'])).toBe(true)
    expect(at(['2027-04-16'], [])).toBe(false)
    expect(at(['2027-04-16', '2027-04-17'], ['2027-04-16'])).toBe(false)
  })

  it('oublie la nuit pour une journée', () => {
    const day = pick({ formula: 'jour', campers: 5, linen: true })
    expect([day.lodgingId, day.campers, day.linen, day.donkeysDay]).toEqual([null, 0, false, 0])
    expect(settle({ ...day, people: 200 }, catalog).people).toBe(80)
  })
})

describe('le déroulé', () => {
  it('ouvre la salle le vendredi soir et rend tout le dimanche à 18h', () => {
    const weekend = pick({ arrival: '2027-04-16' })
    const days = buildProgram(weekend, catalog)
    expect(days.map((day) => day.items.map((item) => item.time))).toEqual([['16h', '18h'], ['Journée'], ['Journée', '18h']])
    expect(days[1].items[0].detail).toBe('Journée et soirée')
    expect(stayLine(weekend, catalog)).toBe('Le week-end · du vendredi 16 avril, 16h au dimanche 18 avril, 18h · 15 personnes')
  })

  it('réunit les jours identiques d’une semaine', () => {
    const week = pick({ formula: 'semaine', arrival: '2027-04-19' })
    expect(buildProgram(week, catalog).map(({ rank, lastRank }) => [rank, lastRank])).toEqual([[0, undefined], [1, 3], [4, undefined]])
    expect(endsAt(catalog, week)).toBe('17:00')
    expect(buildProgram(week, catalog)[0].items.map((item) => item.time)).toEqual(['8h', '16h'])
  })
})
