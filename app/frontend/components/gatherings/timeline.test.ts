import { describe, expect, it } from 'vitest'

import { duration, meetingClock } from './timeline'

// Dates locales : le test ne dépend pas du fuseau de la machine.
const at = (hours: number, minutes = 0) => new Date(2026, 11, 17, hours, minutes)
const START = at(9).toISOString()
const END = at(12).toISOString()

describe('meetingClock', () => {
  it('compte le temps restant pendant la réunion', () => {
    const clock = meetingClock(at(10, 27), START, END, 5, 14)!
    expect(clock.phase).toBe('running')
    expect(clock.clock).toBe('10 h 27')
    expect(clock.text).toBe('il reste 1 h 33 · fin à 12 h')
    expect(Math.round(clock.pct)).toBe(48)
    expect(clock.hours.map((hour) => hour.label)).toEqual(['10 h', '11 h'])
    expect(clock.startLabel).toBe('9 h')
  })

  it('compare l’ordre du jour à l’horloge', () => {
    expect(meetingClock(at(10, 27), START, END, 5, 14)!.pace).toEqual({ kind: 'late', label: 'En retard de 2 points' })
    expect(meetingClock(at(10, 0), START, END, 5, 14)!.pace).toEqual({ kind: 'ok', label: 'Dans les temps' })
  })

  it('donne les minutes par point restant', () => {
    expect(meetingClock(at(10, 27), START, END, 5, 14)!.rhythm?.text).toBe('≈ 10 min par point restant pour finir à 12 h')
    expect(meetingClock(at(11, 50), START, END, 5, 14)!.rhythm?.kind).toBe('tight')
    expect(meetingClock(at(11, 0), START, END, 14, 14)!.rhythm?.text).toBe('Tous les points sont traités')
  })

  it('passe au dernier quart d’heure puis au dépassement', () => {
    expect(meetingClock(at(11, 48), START, END, 10, 14)!).toMatchObject({ phase: 'last', text: 'Plus que 12 min' })
    const over = meetingClock(at(12, 8), START, END, 12, 14)!
    expect(over).toMatchObject({ phase: 'over', text: 'Dépassement : 8 min', pct: 100 })
    expect(over.rhythm?.text).toBe('Heure de fin passée · 2 points à reporter ?')
  })

  it('annonce le début avant l’heure', () => {
    const clock = meetingClock(at(8, 50), START, END, 0, 14)!
    expect(clock).toMatchObject({ phase: 'before', text: 'on commence dans 10 min', pct: 0, pace: null })
  })

  it('ne montre rien pour un rassemblement de plusieurs jours', () => {
    expect(meetingClock(at(10), START, new Date(2026, 11, 19, 17).toISOString(), 0, 3)).toBeNull()
  })

  it('ne montre rien la veille ni le lendemain', () => {
    expect(meetingClock(at(7, 30), START, END, 0, 14)).toBeNull()
    expect(meetingClock(new Date(2026, 11, 18, 10), START, END, 14, 14)).toBeNull()
  })

  it('écrit les durées', () => {
    expect(duration(8)).toBe('8 min')
    expect(duration(93)).toBe('1 h 33')
  })
})
