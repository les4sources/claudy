import { expect, it, vi } from 'vitest'

import { keepOfflineCopies } from './offline_copies'

const post = vi.fn()
const arrive = (url: string) => document.dispatchEvent(new CustomEvent('inertia:success', { detail: { page: { url } } }))

it('demande la copie des écrans relisibles, au plus toutes les cinq minutes', () => {
  Object.defineProperty(navigator, 'serviceWorker', { configurable: true, value: { controller: { postMessage: post } } })
  let now = 0
  const stop = keepOfflineCopies(() => now)

  arrive('/aujourdhui')
  arrive('/stays')
  arrive('/aujourdhui')
  expect(post).toHaveBeenCalledTimes(1)
  expect(post).toHaveBeenCalledWith({ type: 'claudy:keep-page', url: 'http://localhost:3000/aujourdhui' })

  now = 6 * 60 * 1000
  arrive('/aujourdhui')
  expect(post).toHaveBeenCalledTimes(2)
  stop()
})
