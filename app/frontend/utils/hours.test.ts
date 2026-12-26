import { describe, expect, it } from 'vitest'

import { hours, readHours, roughHours } from './hours'

describe('hours', () => {
  it('écrit une durée sans espace, à la virgule', () => {
    expect(hours(3)).toBe('3h')
    expect(hours(12.5)).toBe('12,5h')
    expect(hours(0.25)).toBe('0,25h')
    expect(roughHours(4.26)).toBe('4,3h')
  })

  it('lit ce qui est tapé, avec une virgule ou un point', () => {
    expect(readHours('1,5')).toBe(1.5)
    expect(readHours('1.5')).toBe(1.5)
    expect(readHours('')).toBe(0)
    expect(readHours('deux')).toBeNull()
    expect(readHours('-1')).toBeNull()
  })
})
