import { describe, expect, it } from 'vitest'

import { takePlace } from './reorder'

describe('takePlace', () => {
  it('pose l’élément à la place visée, vers le haut comme vers le bas', () => {
    expect(takePlace([1, 2, 3], 3, 1)).toEqual([3, 1, 2])
    expect(takePlace([1, 2, 3], 1, 3)).toEqual([2, 3, 1])
    expect(takePlace([1, 2, 3], 1, 2)).toEqual([2, 1, 3])
  })
})
