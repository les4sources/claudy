import { describe, expect, it } from 'vitest'

import { blankLine, duplicate, isEmpty, lineCents, toKm, totalCents } from './lines'

const line = (patch = {}) => ({ ...blankLine('2027-01-10'), ...patch })

describe('les lignes d’une note', () => {
  it('reprend la date et le pôle de la ligne précédente', () => {
    const next = blankLine('2027-01-10', line({ spentOn: '2027-01-04', teamId: '3', label: 'Vis', amount: '12' }))
    expect(next).toMatchObject({ spentOn: '2027-01-04', teamId: '3', label: '', amount: '', id: null })
  })

  it('duplique juste en dessous, sans le ticket ni l’identifiant', () => {
    const saved = line({ id: 7, label: 'Yvoir → Dinant', distance: '24', rateCents: 40, receipt: { name: 'a.pdf', url: '/a' } })
    const lines = duplicate([saved, line({ label: 'Autre' })], 0)
    expect(lines.map(({ label }) => label)).toEqual(['Yvoir → Dinant', 'Yvoir → Dinant', 'Autre'])
    expect(lines[1]).toMatchObject({ id: null, rateCents: null, receipt: null, distance: '24' })
    expect(lines[1].key).not.toBe(lines[0].key)
  })

  it('additionne les montants tapés à la belge', () => {
    expect(totalCents([line({ amount: '12,50' }), line({ amount: '1.200' }), line({ amount: 'abc' })], false, 0)).toBe(121250)
  })

  it('calcule un trajet à l’indemnité figée, sinon à celle du jour', () => {
    expect(lineCents(line({ distance: '10,5', rateCents: 40 }), true, 43)).toBe(420)
    expect(lineCents(line({ distance: '10' }), true, 43)).toBe(430)
  })

  it('lit les kilomètres', () => {
    expect(toKm('12,5')).toBe(12.5)
    expect(toKm('douze')).toBeNull()
  })

  it('ne compte pas une ligne où rien n’est tapé', () => {
    expect(isEmpty(line())).toBe(true)
    expect(isEmpty(line({ amount: '5' }))).toBe(false)
    expect(isEmpty(line({ id: 3 }))).toBe(false)
  })
})
