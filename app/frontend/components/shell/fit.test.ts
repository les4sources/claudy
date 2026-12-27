import { describe, expect, it } from 'vitest'

import { overflowing } from './fit'

const bar = { widths: [100, 100, 100, 100], current: -1, more: 60, gap: 2 }

describe('overflowing', () => {
  it('ne range rien quand tout tient', () => {
    expect(overflowing({ ...bar, room: 406 })).toEqual([])
  })

  it('range depuis la fin, en gardant la place de « Plus »', () => {
    expect(overflowing({ ...bar, room: 380 })).toEqual([3])
    expect(overflowing({ ...bar, room: 300 })).toEqual([2, 3])
  })

  it('garde l’entrée où l’on se trouve', () => {
    expect(overflowing({ ...bar, current: 3, room: 300 })).toEqual([1, 2])
    expect(overflowing({ ...bar, current: 3, room: 10 })).toEqual([0, 1, 2])
  })
})
