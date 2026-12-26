import { fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, expect, it, vi } from 'vitest'

import Index, { type Props } from './index'

const { sendVisit } = vi.hoisted(() => ({ sendVisit: vi.fn() }))
vi.mock('@inertiajs/react', async (original) => ({ ...(await original<object>()), Head: () => null }))
vi.mock('../../utils/visits', async (original) => ({ ...(await original<object>()), sendVisit }))
afterEach(() => vi.clearAllMocks())

const props = (over: Partial<Props> = {}): Props => ({
  notifications: [
    { id: 1, title: 'Camille a commenté', body: 'Merci !', at: '3 août 2026 à 10h40', read: false, href: '/notifications/1' },
    { id: 2, title: 'Alex a répondu', body: null, at: '2 août 2026 à 18h', read: true, href: '/notifications/2' },
  ],
  unread: 1, byEmail: true, page: 1, pages: 1, total: 2, perPage: 30, ...over,
})

it('dit ce qui reste à lire, et marque les non lues en toutes lettres', () => {
  render(<Index {...props()} />)
  expect(screen.getByText(/1 notification à lire/)).toBeTruthy()
  expect(screen.getByRole('link', { name: /Camille a commenté/ }).textContent).toContain('Non lue')
  expect(screen.getByRole('link', { name: /Alex a répondu/ }).textContent).not.toContain('Non lue')
})

it('tout est lu : plus de bouton « Tout marquer »', () => {
  render(<Index {...props({ unread: 0 })} />)
  expect(screen.queryByRole('button', { name: /Tout marquer/ })).toBeNull()
})

it('la case par email s’enregistre d’elle-même, et revient si c’est refusé', async () => {
  sendVisit.mockRejectedValue(new Error('refus'))
  render(<Index {...props()} />)
  const box = screen.getByRole('checkbox') as HTMLInputElement
  fireEvent.click(box)
  expect(sendVisit).toHaveBeenCalledWith('patch', '/notifications/preferences', { user: { notify_by_email: '0' } })
  expect(box.checked).toBe(false)
  await waitFor(() => expect(box.checked).toBe(true))
})
