import { describe, expect, it } from 'vitest'

import { balance, partParams, restFor } from './parts'

const amounts = (...values: string[]) => values.map((amount) => ({ amount }))

describe('la répartition d’une ligne', () => {
  it('dit ce qui reste d’une entrée', () => {
    expect(balance(amounts('100', '20,50'), 15000)).toEqual({ rest: 2950, exceeds: false, over: 0 })
  })

  it('compte une sortie en négatif', () => {
    expect(balance(amounts('-30', '-20'), -5000)).toEqual({ rest: 0, exceeds: false, over: 0 })
    expect(restFor(amounts('-30'), -5000)).toBe(-2000)
  })

  it('refuse des parts qui dépassent la ligne, ou de sens contraire', () => {
    expect(balance(amounts('100', '60'), 15000)).toMatchObject({ exceeds: true, over: 1000 })
    expect(balance(amounts('-10'), 15000).exceeds).toBe(false)
    expect(balance(amounts('200'), -5000).exceeds).toBe(true)
  })

  it('ne propose rien quand il ne reste rien', () => {
    expect(restFor(amounts('150'), 15000)).toBeNull()
  })

  it('envoie un montant que Rails lit sans se tromper de milliers', () => {
    expect(partParams({ key: 'a', id: 7, accountId: '3', teamId: '', entityId: '1', amount: '1 234,5' })).toEqual({
      id: 7,
      general_account_id: '3',
      team_id: '',
      legal_entity_id: '1',
      amount: '1234,50',
    })
  })
})
