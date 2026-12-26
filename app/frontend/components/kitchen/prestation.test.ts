import { describe, expect, it } from 'vitest'

import { blankPrestation, cellKey, checkedCells, estimate, fill, problems, toBlock } from './prestation'
import type { Day } from './types'

const day = (date: string): Day => ({ date, weekday: 'ven', short: '8/1', label: 'vendredi 8 janvier', edge: null })
const days = [day('2027-01-08'), day('2027-01-09')]
const rates = {
  kinds: [
    { value: 'repas', label: 'Repas', rateCents: 1500 },
    { value: 'apero', label: 'Apéro', rateCents: 1000 },
  ],
  gouterCents: 700,
  trioCents: 3500,
}
const repas = { ...blankPrestation(0), kind: 'repas', people: '10' }

describe('Une prestation de cuisine', () => {
  it('compte une journée complète au prix de la formule trio, le reste au service', () => {
    const cells = [...fill(repas, [days[0]], 'all'), cellKey('2027-01-09', 'midi'), cellKey('2027-01-09', 'gouter')]
    expect(estimate({ ...repas, cells }, days, rates)).toEqual({ services: 5, cents: 35000 + 15000 + 7000 })
  })

  it('oublie la formule quand un prix est imposé', () => {
    expect(estimate({ ...repas, unitPrice: '10,50', cells: fill(repas, [days[0]], 'all') }, days, rates).cents).toBe(31500)
  })

  it('n’envoie ni le goûter d’un apéro ni les jours d’un autre séjour', () => {
    const cells = [cellKey('2027-01-08', 'gouter'), cellKey('2027-01-08', 'soir'), cellKey('2026-05-01', 'soir')]
    const apero = { ...repas, kind: 'apero', cells }
    expect(checkedCells(apero, days)).toEqual([{ day: '2027-01-08', moment: 'soir' }])
    expect(toBlock(apero, days)).toMatchObject({ kind: 'apero', date: '', grid: { '2027-01-08': { soir: '1' } } })
  })

  it('sans grille, envoie la date et le moment ; le prix part au point', () => {
    const block = toBlock({ ...repas, date: '2027-02-01', moment: 'soir', unitPrice: '1 200,5' }, [])
    expect(block).toMatchObject({ date: '2027-02-01', moment: 'soir', unit_price: '1200.50' })
    expect(block).not.toHaveProperty('grid')
  })

  it('dit tout de suite ce qui manque', () => {
    expect(Object.keys(problems({ kind: '', people: '0', unitPrice: 'dix' }, 'p.'))).toEqual(['p.kind', 'p.people', 'p.unitPrice'])
  })
})
