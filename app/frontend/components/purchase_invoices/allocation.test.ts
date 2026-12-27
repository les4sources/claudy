import { describe, expect, it } from 'vitest'

import { allocate, blankLine, convert, isEmpty, vatOf, type InvoiceLine } from './allocation'

const line = (amount: string, vatRate = '21', more: Partial<InvoiceLine> = {}): InvoiceLine => ({ ...blankLine(), amount, vatRate, ...more })

describe('la ventilation d’une facture d’achat', () => {
  it('ajoute la TVA aux montants HTVA et l’extrait des montants TVA comprise', () => {
    expect(vatOf(10_000, 21, false)).toBe(2_100)
    expect(vatOf(12_778, 6, true)).toBe(723)
    expect(vatOf(-12_778, 6, true)).toBe(-723)
    expect(vatOf(5_000, 0, false)).toBe(0)
  })

  it('compare le total TVA comprise aux lignes tapées HTVA', () => {
    expect(allocate([line('1189,11')], false, 143_882)).toEqual({ netCents: 118_911, vatCents: 24_971, remainingCents: 0 })
    expect(allocate([line('100')], false, 20_000).remainingCents).toBe(7_900)
  })

  // Les mêmes chiffres que le spec de `PurchaseInvoice#compute_vat`.
  it('arrondit la TVA par taux, sur la somme des bases', () => {
    const lines = [line('127,78', '6'), line('160,51', '6'), line('60,80')]
    expect(allocate(lines, true, 34_909)).toEqual({ netCents: 34_909 - 1_632 - 1_055, vatCents: 1_632 + 1_055, remainingCents: 0 })
  })

  it('convertit les montants tapés quand on change de mode', () => {
    expect(convert(line('100'), true).amount).toBe('121')
    expect(convert(line('121'), false).amount).toBe('100')
    expect(convert(line('127,78', '6'), false).amount).toBe('120,55')
    expect(convert(line(''), true).amount).toBe('')
  })

  it('ne garde pas une ligne ajoutée où rien n’est tapé', () => {
    expect(isEmpty(blankLine())).toBe(true)
    expect(isEmpty(line('', '21', { accountId: '4' }))).toBe(false)
    expect(isEmpty(line('', '21', { id: 7 }))).toBe(false)
  })
})
