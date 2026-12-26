import { router } from '@inertiajs/react'
import { render, screen } from '@testing-library/react'
import { act } from 'react'
import { afterEach, expect, test, vi } from 'vitest'

import { DetailDialog } from './DetailDialog'
import type { VerdictDetail } from './types'

const detail: VerdictDetail = {
  part: 'incoming', over: 'Fondation', title: 'À encaisser', intro: 'Reste dû.', whenLabel: 'Attendu le', totalCents: 80000,
  groups: [{ label: 'Séjours passés', totalCents: 80000, url: null, warning: null,
    rows: [{ key: 's1', label: 'Groupe exemple', amountCents: 80000, url: '/stays/1', stay: true, badge: null, sub: null, when: 'En retard' }] }],
  link: null,
}

afterEach(() => vi.restoreAllMocks())

test('charge la liste à l’ouverture, sans changer l’adresse', () => {
  const reload = vi.spyOn(router, 'reload').mockImplementation(() => undefined)
  const asked = { structure: 3, part: 'incoming' } as const
  const { rerender } = render(<DetailDialog asked={asked} onClose={() => {}} />)

  expect(reload).toHaveBeenCalledWith(expect.objectContaining({ only: ['detail'], data: { detail: 'incoming', structure: 3 }, preserveUrl: true }))
  expect(screen.getByRole('status')).toBeTruthy()

  act(() => reload.mock.calls[0][0]?.onSuccess?.({} as never))
  rerender(<DetailDialog asked={asked} detail={detail} onClose={() => {}} />)
  expect(screen.getByRole('heading', { name: 'À encaisser' })).toBeTruthy()
  expect(screen.getByRole('link', { name: 'Groupe exemple' }).getAttribute('data-action')).toBe('stay-details#open')
})
