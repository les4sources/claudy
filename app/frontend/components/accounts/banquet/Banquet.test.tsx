import { act, fireEvent, render, screen } from '@testing-library/react'
import { afterEach, beforeEach, expect, test, vi } from 'vitest'

import type { AvatarPerson } from '../../ui'
import Banquet from './Banquet'
import { garlands, setBanquet, thanksTo } from './scene'
import { alreadySeen, markSeen } from './seen'
import { CUE } from './song'

const person = (name: string, photoUrl: string | null = null): AvatarPerson => ({ name, initials: name[0], tone: 'y', photoUrl })
const steph = person('Steph')
const guests = ['Béné', 'Gaëlle', 'Malau'].map((name) => person(name))

const reduceMotion = (matches: boolean) => vi.stubGlobal('matchMedia', () => ({ matches }))

beforeEach(() => vi.useFakeTimers())
afterEach(() => {
  vi.useRealTimers()
  vi.unstubAllGlobals()
  window.sessionStorage.clear()
})

test('remercie tous les cuisiniers, par leur prénom', () => {
  expect(thanksTo([steph])).toBe('Merci Steph !')
  expect(thanksTo([steph, person('Eline')])).toBe('Merci Steph et Eline !')
  expect(thanksTo([steph, person('Eline Dupont'), person('Timéo')])).toBe('Merci Steph, Eline et Timéo !')
})

test('une guirlande trop longue passe sur plusieurs, sans couper un mot', () => {
  expect(garlands('Merci Steph !', 28)).toEqual(['Merci Steph\u00a0!'])
  expect(garlands('Merci Steph et Eline !', 13)).toEqual(['Merci Steph', 'et Eline\u00a0!'])
})

test('chaque instant de la chanson se dessine, avec photo ou initiales', () => {
  const root = document.createElement('div')
  const draw = setBanquet(root, { cooks: [steph, person('Eline', '/eline.jpg')], guests: [person('Béné')] }, CUE, () => 0)
  for (let t = 0; t < CUE.end + 5; t += 0.25) draw(t)

  expect(root.innerHTML).not.toContain('NaN')
  expect(root.querySelectorAll('.is-cook')).toHaveLength(2)
  expect(root.querySelector('img')?.getAttribute('src')).toBe('/eline.jpg')
})

test('« De rien ! » referme le banquet et rend la page', () => {
  reduceMotion(true)
  const app = document.body.appendChild(document.createElement('div'))
  app.id = 'app'
  const onClose = vi.fn()
  const { unmount } = render(<Banquet cooks={[steph]} guests={guests} onClose={onClose} />)
  expect(screen.getByRole('dialog', { name: 'Merci Steph !' })).toBeTruthy()
  expect(app.hasAttribute('inert')).toBe(true)

  fireEvent.click(screen.getByRole('button', { name: 'De rien !' }))
  act(() => vi.advanceTimersByTime(600))
  expect(onClose).toHaveBeenCalledOnce()
  unmount()
  expect(app.hasAttribute('inert')).toBe(false)
  app.remove()
})

test('Échap quitte sans attendre la fin de la chanson', () => {
  reduceMotion(false)
  const onClose = vi.fn()
  render(<Banquet cooks={[steph]} guests={guests} onClose={onClose} />)
  expect(screen.queryByRole('button', { name: 'De rien !' })).toBeNull()

  fireEvent.keyDown(window, { key: 'Escape' })
  act(() => vi.advanceTimersByTime(600))
  expect(onClose).toHaveBeenCalledOnce()
})

test('le banquet d’une session ne se rejoue pas', () => {
  expect(alreadySeen(12)).toBe(false)
  markSeen(12)
  expect(alreadySeen(12)).toBe(true)
  expect(alreadySeen(13)).toBe(false)
})
