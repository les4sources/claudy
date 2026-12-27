import { describe, expect, it } from 'vitest'

import { centsToInput, formatEuros, toCents } from './money'

describe('toCents', () => {
  it.each([
    ['12,50', 1250],
    ['12.5', 1250],
    ['1 200', 120000],
    ['1.200,50', 120050],
    ['1.200', 120000],
    ['12.500 €', 1250000],
    ['1.200.000,5', 120000050],
    ['12.50', 1250],
    ['-3', -300],
    [' 7 € ', 700],
    [',5', 50],
  ])('lit « %s »', (text, cents) => expect(toCents(text)).toBe(cents))

  it.each(['', 'abc', '12,555', '1,2,3', '1.2,5', '0.500', '12.5555'])('refuse « %s »', (text) => expect(toCents(text)).toBeNull())
})

describe('centsToInput', () => {
  it('écrit comme on tape', () => {
    expect(centsToInput(1250)).toBe('12,50')
    expect(centsToInput(1200)).toBe('12')
    expect(centsToInput(-305)).toBe('-3,05')
    expect(centsToInput(null)).toBe('')
  })
})

describe('formatEuros', () => {
  it('arrondit un demi-euro pareil des deux côtés de zéro', () => {
    expect([18_550, -18_550, 0, -20].map((cents) => formatEuros(cents).replace(/\s/g, ' '))).toEqual(['186 €', '−186 €', '0 €', '0 €'])
  })
})
