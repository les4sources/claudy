import { describe, expect, it, vi } from 'vitest'

import { guardTurboHistory } from './inertia_turbo'

function fakeWindow() {
  const target = new EventTarget()
  const reload = vi.fn()
  const win = Object.assign(target, { location: { reload } }) as unknown as Window
  return { win, reload }
}

describe('guardTurboHistory', () => {
  it('recharge la page en revenant sur une entrée posée par Turbo, et la cache à Inertia', () => {
    const { win, reload } = fakeWindow()
    guardTurboHistory(win)
    const inertia = vi.fn()
    win.addEventListener('popstate', inertia)

    win.dispatchEvent(new PopStateEvent('popstate', { state: { turbo: { restorationIdentifier: 'x' } } }))

    expect(reload).toHaveBeenCalledOnce()
    expect(inertia).not.toHaveBeenCalled()
  })

  it('laisse Inertia gérer ses propres entrées', () => {
    const { win, reload } = fakeWindow()
    guardTurboHistory(win)
    const inertia = vi.fn()
    win.addEventListener('popstate', inertia)

    win.dispatchEvent(new PopStateEvent('popstate', { state: { page: { component: 'x' } } }))
    win.dispatchEvent(new PopStateEvent('popstate', { state: null }))

    expect(reload).not.toHaveBeenCalled()
    expect(inertia).toHaveBeenCalledTimes(2)
  })
})
