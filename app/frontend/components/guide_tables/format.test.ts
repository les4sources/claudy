import { describe, expect, it } from 'vitest'

import { stickyOffsets } from './columns'
import { moneyLabel, peopleOf, plainText, resolvePage } from './format'
import type { Column } from './types'

const pages = [{ id: 12, title: 'Gérer les poules', section: 'Passation', url: '/guide/pages/12', empty: true }]
const people = [{ id: 3, name: 'Sébastien Durand', initials: 'SD', tone: 'o', photoUrl: null, active: true }]

describe('affichage des cellules', () => {
  it('écrit les montants à la belge', () => {
    expect(moneyLabel('1250,5')).toBe('1\u202f250,50 €'.replace('\u202f', (1250).toLocaleString('fr-BE').charAt(1)))
    expect(moneyLabel('50€')).toBe('50 €')
    expect(moneyLabel('à voir')).toBe('à voir')
  })

  it('retrouve un chapitre du Guide et les personnes', () => {
    expect(resolvePage('guide:12', pages)?.title).toBe('Gérer les poules')
    expect(resolvePage('https://exemple.be', pages)).toBeNull()
    expect(peopleOf([3, 'Mag'], people).map((person) => person.name)).toEqual(['Sébastien Durand', 'Mag'])
    expect(plainText('guide:12', people, pages)).toBe('Gérer les poules')
  })

  it('décale les colonnes figées depuis la colonne des numéros', () => {
    const column = (width: number): Column => ({ id: `c${width}`, name: 'x', type: 'text', options: [], width })
    expect(stickyOffsets([column(170), column(160), column(300)], 2)).toEqual([84, 254, -1])
  })
})
