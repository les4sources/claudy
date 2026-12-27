import { afterEach, expect, it, vi } from 'vitest'

import { fullLoadWhenNotInertia } from './full_load'

const go = vi.fn()
const emit = (name: string, detail: unknown) => {
  const event = new CustomEvent(`inertia:${name}`, { detail, cancelable: true })
  document.dispatchEvent(event)
  return event
}
const visit = (extra = {}) => ({ method: 'get', url: new URL('http://localhost/stays'), async: false, prefetch: false, only: [], except: [], ...extra })
const answer = (sent: object, headers = {}) => {
  emit('start', { visit: sent })
  const event = emit('httpException', { response: { status: 200, headers, data: '<html>' } })
  emit('finish', { visit: sent })
  return event.defaultPrevented
}

const stop = fullLoadWhenNotInertia(go)
afterEach(() => go.mockReset())
afterAll(() => stop())

it('ouvre pour de bon une page qui n’est pas un écran React', () => {
  expect(answer(visit())).toBe(true)
  expect(go).toHaveBeenCalledWith('http://localhost/stays')
})

it('ne rejoue ni un envoi, ni un morceau d’écran, ni un écran d’erreur React', () => {
  expect(answer(visit({ method: 'post' }))).toBe(false)
  expect(answer(visit({ only: ['detail'] }))).toBe(false)
  expect(answer(visit(), { 'x-inertia': 'true' })).toBe(false)
  expect(go).not.toHaveBeenCalled()
})
