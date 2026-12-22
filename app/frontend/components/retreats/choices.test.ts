import { describe, expect, it } from 'vitest'

import { change, dayState, initialChoices, settle } from './choices'
import { buildProgram, stayLine } from './program'
import { testCatalog } from './test_catalog'

const catalog = testCatalog()
const initial = initialChoices(catalog)
const pick = (patch: Parameters<typeof change>[1], from = initial) => change(from, patch, catalog)

describe('dayState', () => {
  it('avec nuit, seulement du lundi au jeudi, départ compris', () => {
    const states = ['2027-03-07', '2027-03-08', '2027-03-10', '2027-03-11', '2027-03-12'].map((day) => dayState(catalog, initial, day))
    expect(states).toEqual(['off', 'free', 'free', 'off', 'off'])
    expect(dayState(catalog, pick({ formula: 'long' }), '2027-03-10')).toBe('off')
    expect(dayState(catalog, pick({ formula: 'jour' }), '2027-03-13')).toBe('free')
  })

  it('complet quand aucun gîte assez grand n’est libre', () => {
    const busy = testCatalog()
    busy.lodgings[1].busy = ['2027-03-10']
    busy.lodgings[2].closed = ['2027-03-11']
    expect(dayState(busy, initial, '2027-03-10')).toBe('full')
    // La Chevêche suffit à un petit groupe.
    expect(dayState(busy, change(initial, { people: 8 }, busy), '2027-03-10')).toBe('free')
  })

  it('complet quand les deux salles sont prises', () => {
    const busy = testCatalog()
    busy.halls.forEach((hall) => (hall.busy = ['2027-03-10']))
    expect(dayState(busy, initial, '2027-03-10')).toBe('full')
    expect(dayState(busy, initial, '2027-03-08')).toBe('free')
  })
})

describe('change', () => {
  it('propose le plus petit gîte qui convient', () => {
    expect(initial.lodgingId).toBe(2)
    expect(pick({ people: 8 }).lodgingId).toBe(1)
  })

  it('emmène les dormeurs avec le groupe, dans les bornes', () => {
    expect(pick({ people: 20 })).toMatchObject({ people: 16, sleepers: 16, donkeysPeople: 12, discPeople: 16 })
    const some = pick({ sleepers: 9 })
    expect(pick({ people: 14 }, some).sleepers).toBe(9)
    expect(pick({ people: 7 }, some).sleepers).toBe(7)
  })

  it('oublie la date qui ne convient plus à la formule', () => {
    const wednesday = pick({ arrival: '2027-03-10' })
    expect(wednesday.arrival).toBe('2027-03-10')
    expect(pick({ formula: 'long' }, wednesday).arrival).toBeNull()
  })

  it('remplit la salle à chaque formule, sans gîte pour la journée', () => {
    expect(pick({ formula: 'long' }).slots).toEqual({ 0: ['jour', 'soir'], 1: ['jour', 'soir'], 2: ['jour'] })
    expect(pick({ formula: 'jour', facilitator: true, tiny: true })).toMatchObject({ slots: { 0: ['jour'] }, lodgingId: null, tiny: false, donkeysDay: 0 })
  })

  it('décoche la tiny house prise et change de salle occupée', () => {
    const busy = testCatalog()
    busy.tiny!.busy = ['2027-03-10']
    busy.halls[0].busy = ['2027-03-10']
    const chosen = settle({ ...initial, facilitator: true, tiny: true, arrival: '2027-03-10' }, busy)
    expect(chosen).toMatchObject({ tiny: false, facilitator: true, hall: 'grande_salle' })
  })
})

describe('programme', () => {
  it('déroule le séjour jour par jour', () => {
    const days = buildProgram(pick({ arrival: '2027-03-10', donkeys: true, disc: true }), catalog)
    expect(days.map((day) => day.items.map((item) => `${item.time} ${item.title}`))).toEqual([
      ['16h Arrivée', 'Puis Petite Salle', 'Soir Nuit sur place'],
      ['Journée Petite Salle', '10h-12h Rencontre avec le troupeau d’ânes', 'À caler Découverte du disc-golf', '17h Départ'],
    ])
  })

  it('résume les dates, connues ou à convenir', () => {
    expect(stayLine(pick({ arrival: '2027-03-10' }), catalog)).toBe('Le 24h résidentiel · du mercredi 10 mars, 16h au jeudi 11 mars, 17h · 12 personnes')
    expect(stayLine(pick({ mode: 'flexible', months: ['2027-05', '2027-04'] }), catalog)).toBe('Le 24h résidentiel · en avril ou mai, dates à convenir · 12 personnes')
  })
})
