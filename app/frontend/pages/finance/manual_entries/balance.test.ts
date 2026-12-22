import { describe, expect, it } from 'vitest'

import { balanceOf, longDate, type FormLine } from './balance'

const line = (debit: string, credit: string): FormLine => ({ accountId: '1', debit, credit, thirdPartyId: '', teamId: '', label: '' })

describe('balanceOf', () => {
  it('additionne les deux colonnes et dit si elles tombent juste', () => {
    expect(balanceOf([line('1 200,50', ''), line('', '1200.5')])).toEqual({ debitCents: 120050, creditCents: 120050, balanced: true })
    expect(balanceOf([line('10', ''), line('', '9,99')]).balanced).toBe(false)
  })

  it('ne compte pas un montant illisible', () => {
    expect(balanceOf([line('douze', ''), line('', '')]).debitCents).toBe(0)
  })
})

describe('longDate', () => {
  it('écrit le mois en toutes lettres', () => {
    expect(longDate('2027-01-01')).toBe('1 janvier 2027')
  })
})
