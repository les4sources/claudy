import { router } from '@inertiajs/react'
import { fireEvent, render, screen } from '@testing-library/react'
import { beforeEach, describe, expect, it, vi } from 'vitest'

import { sendVisit } from '../../utils/visits'
import { ActionItem } from './ActionItem'
import type { LiveAction } from './types'

vi.mock('../../utils/visits', async (original) => ({ ...(await original<typeof import('../../utils/visits')>()), sendVisit: vi.fn() }))

const action = (extra: Partial<LiveAction> = {}): LiveAction => ({
  id: 1, label: 'Tondre', url: '/cycle_actions/1', category: { value: 'ponctuelle', label: 'Ponctuelle', tone: 'neutral' },
  completed: false, hours: 4, unitHours: 4, occurrences: 1, completedOccurrences: 0, deferralCount: 0,
  actualHours: 0, economic: false, team: null, teamId: '', copiedTo: null, ...extra,
})
const drag = { dragging: false, onDragStart: vi.fn(), onDragEnd: vi.fn(), onDropBefore: vi.fn() }
const show = (extra: Partial<LiveAction> = {}, { nextCycle = 'Cycle de printemps' as string | null, readonly = false } = {}) =>
  render(
    <ul>
      <ActionItem action={action(extra)} readonly={readonly} nextCycle={nextCycle} newCycleUrl="/cycles/new" choices={{ categories: [], teams: [] }} onMove={{}} drag={drag} />
    </ul>,
  )
const names = () => screen.getAllByRole('button').map((button) => button.getAttribute('aria-label') ?? button.textContent)

describe('ActionItem', () => {
  beforeEach(() => {
    vi.mocked(sendVisit).mockReset().mockResolvedValue(undefined)
  })

  it('nomme chaque bouton de la ligne', () => {
    show({ actualHours: 1 })
    expect(names()).toEqual([
      'Retirer une heure réelle à « Tondre »',
      'Ajouter une heure réelle à « Tondre »',
      'Modifier',
      'Copier au cycle suivant (Cycle de printemps)',
      'Passer au cycle suivant (Cycle de printemps)',
      'Archiver sans la faire',
      'Plus de gestes pour « Tondre »',
    ])
    expect(screen.getByText('1h réel')).toBeTruthy()
    expect(screen.getByText('4h estimé')).toBeTruthy()
  })

  it('suit l’état de l’action : économique, copiée, faite', () => {
    show({ completed: true, economic: true, copiedTo: 'Cycle de printemps' })
    expect(names()).toEqual([
      'Ajouter une heure réelle à « Tondre »',
      'Modifier',
      'Retirer la copie du cycle suivant (Cycle de printemps)',
      'Archiver (faite)',
      'Plus de gestes pour « Tondre »',
    ])
    expect(screen.getByText('Économique')).toBeTruthy()
    expect(screen.getByText('Copiée dans Cycle de printemps')).toBeTruthy()
  })

  it('invite à créer le cycle suivant quand il manque', () => {
    show({}, { nextCycle: null })
    expect(screen.queryByRole('button', { name: /cycle suivant/ })).toBeNull()
    fireEvent.click(screen.getByRole('button', { name: 'Plus de gestes pour « Tondre »' }))
    expect(screen.getByText('Créer le cycle suivant')).toBeTruthy()
  })

  it('demande confirmation avant de supprimer', () => {
    const remove = vi.spyOn(router, 'delete').mockImplementation(() => undefined)
    show()
    fireEvent.click(screen.getByRole('button', { name: 'Plus de gestes pour « Tondre »' }))
    fireEvent.click(screen.getByText('Supprimer'))
    expect(remove).not.toHaveBeenCalled()
    expect(screen.getByText('Supprimer cette action ?')).toBeTruthy()
  })

  it('coche une action répétée une fois à la fois', () => {
    const patch = vi.spyOn(router, 'patch').mockImplementation(() => undefined)
    show({ hours: 33, unitHours: 11, occurrences: 3, completedOccurrences: 2 })
    expect(screen.getByText('3 × 11h = 33h')).toBeTruthy()
    fireEvent.click(screen.getByRole('button', { name: 'Une fois de plus pour « Tondre » (2 sur 3 faits)' }))
    expect(patch).toHaveBeenLastCalledWith('/cycle_actions/1/complete_occurrence', { direction: 'up' }, expect.anything())
    fireEvent.click(screen.getByRole('button', { name: 'Une fois de moins pour « Tondre » (2 sur 3 faits)' }))
    expect(patch).toHaveBeenLastCalledWith('/cycle_actions/1/complete_occurrence', { direction: 'down' }, expect.anything())
  })

  it('se lit sans un seul bouton sur un cycle clos', () => {
    show({ occurrences: 2 }, { readonly: true })
    expect(screen.queryAllByRole('button')).toEqual([])
  })
})
