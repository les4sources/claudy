import { describe, expect, it } from 'vitest'

import { usualTimes } from './usual_times'

describe('usualTimes', () => {
  it('donne le début et la fin habituels', () => {
    expect(usualTimes({ startsAt: '09:30', minutes: 90 }, '2027-01-12')).toEqual({ startsAtTime: '09:30', endsAtTime: '11:00', endsAtDate: '2027-01-12' })
  })

  it('passe au lendemain quand la durée dépasse minuit', () => {
    expect(usualTimes({ startsAt: '08:00', minutes: 1440 }, '2027-01-31')).toEqual({ startsAtTime: '08:00', endsAtTime: '08:00', endsAtDate: '2027-02-01' })
  })

  it('compte une heure sans durée, et laisse la date de fin sans date de début', () => {
    expect(usualTimes({ startsAt: '18:00', minutes: null }, '')).toEqual({ startsAtTime: '18:00', endsAtTime: '19:00' })
  })

  it('ne change rien quand les horaires varient', () => {
    expect(usualTimes({ startsAt: null, minutes: 60 }, '2027-01-12')).toEqual({})
  })
})
