import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

import { ALL_EMOJI } from './emoji'
import { dayName, fileSize, fold, lone, plain, plural, rich, when } from './format'
import { seasonOf } from './season'

describe('les mots de la messagerie', () => {
  beforeEach(() => void vi.useFakeTimers({ now: new Date(2026, 11, 30, 15, 0) }))
  afterEach(() => void vi.useRealTimers())

  it('dit le jour et l’heure comme on les lit', () => {
    expect(dayName(+new Date(2026, 11, 30, 8, 5))).toBe('Aujourd’hui')
    expect(dayName(+new Date(2026, 11, 29))).toBe('Hier')
    expect(dayName(+new Date(2026, 11, 1))).toBe('Mardi 1er décembre')
    expect(dayName(+new Date(2025, 11, 24))).toContain('2025')
    expect(when(+new Date(2026, 11, 29, 9, 5))).toMatch(/^hier à 0?9:05$/)
    expect(when(+new Date(2026, 11, 27, 19, 10))).toBe('27 déc. à 19:10')
  })

  it('accorde, mesure et cherche sans accents', () => {
    expect([plural(1, 'réponse'), plural(3, 'réponse')]).toEqual(['1 réponse', '3 réponses'])
    expect([fileSize(138_900), fileSize(2_400_000)]).toEqual(['139 Ko', '2,4 Mo'])
    expect(fold('Béné')).toBe('bene')
    expect(plain('<p>Un</p><ul><li>deux</li><li>trois</li></ul>')).toBe('Un deux trois')
  })

  it('agrandit un emoji seul, pas un chiffre', () => {
    expect([lone('<p>🎉</p>'), lone('<p>12</p>'), lone('<p>Bravo 🎉</p>')]).toEqual([true, false, false])
  })

  it('surligne la mention qui nous vise, et elle seule', () => {
    const html = '<p><span class="mg-at" data-u="1">@Ana</span> <span class="mg-at" data-u="12">@Lou</span></p>'
    expect(rich(html, 1, false).match(/mg-me/g)).toHaveLength(1)
    expect(rich(html, 1, true)).toContain('(modifié)</span></p>')
  })

  it('ne propose pas deux fois le même emoji', () => {
    const all = ALL_EMOJI.map(([emoji]) => emoji)
    expect(new Set(all).size).toBe(all.length)
  })
})

describe('la saison', () => {
  it('neige du 1er décembre au 20 mars, et rien pour le reste de l’année', () => {
    expect([[2026, 11, 1], [2027, 0, 15], [2027, 2, 20]].map(([year, month, day]) => seasonOf(new Date(year, month, day)) !== null)).toEqual([true, true, true])
    expect([[2026, 10, 30], [2027, 2, 21], [2027, 6, 1]].map(([year, month, day]) => seasonOf(new Date(year, month, day)))).toEqual([null, null, null])
  })
})
