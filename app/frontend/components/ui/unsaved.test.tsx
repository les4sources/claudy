import { router } from '@inertiajs/react'
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, beforeAll, describe, expect, it, vi } from 'vitest'

import { installHistoryGuard } from '../../utils/history_guard'
import { Dialog } from './Dialog'
import { MoneyField } from './Field'
import { SearchFilter } from './Filters'
import { PeoplePicker } from './PeoplePicker'
import { SearchableSelect } from './SearchableSelect'
import { UnsavedGuard } from './UnsavedGuard'

const options = [
  { value: 1, label: 'Bar' },
  { value: 2, label: 'Cuisine' },
]
const people = [{ id: 1, name: 'Camille Noël', initials: 'CN', tone: 'g' as const, photoUrl: null }]
const cross = () => fireEvent.click(screen.getByRole('button', { name: 'Fermer' }))

afterEach(() => vi.restoreAllMocks())

describe('Un choix dans une fenêtre', () => {
  it('liste : demande avant de le perdre, mais pas après une simple recherche', () => {
    const onClose = vi.fn()
    render(
      <Dialog open onClose={onClose} title="Ligne">
        <SearchableSelect label="Pôle" options={options} value={1} onChange={() => undefined} />
      </Dialog>,
    )
    const field = screen.getByRole('combobox')
    fireEvent.input(field, { target: { value: 'cui' } })
    fireEvent.keyDown(field, { key: 'Escape' })
    cross()
    expect(onClose).toHaveBeenCalledOnce()
    fireEvent.click(field)
    fireEvent.keyDown(field, { key: 'ArrowDown' })
    fireEvent.keyDown(field, { key: 'Enter' })
    cross()
    expect(onClose).toHaveBeenCalledOnce()
    expect(screen.getByText(/changements non enregistrés/)).toBeTruthy()
  })

  it('personnes : pareil', () => {
    const onClose = vi.fn()
    render(
      <Dialog open onClose={onClose} title="Qui">
        <PeoplePicker label="Qui" people={people} selected={[]} onChange={() => undefined} />
      </Dialog>,
    )
    fireEvent.click(screen.getByRole('button', { name: 'Camille Noël' }))
    cross()
    expect(onClose).not.toHaveBeenCalled()
  })
})

describe('UnsavedGuard', () => {
  // Comme `entrypoints/inertia.tsx` : inscrite avant les écouteurs d’Inertia.
  beforeAll(() => installHistoryGuard())

  it('Retour : revient à la page et demande, puis part si on confirme', async () => {
    window.history.pushState({ page: 'liste' }, '', '/liste')
    window.history.pushState({ page: 'formulaire' }, '', '/formulaire')
    const seen = vi.fn()
    window.addEventListener('popstate', seen)
    render(<UnsavedGuard dirty />)
    act(() => window.history.back())
    await screen.findByText('Quitter sans enregistrer ?')
    await waitFor(() => expect(window.location.pathname).toBe('/formulaire'))
    expect(seen).not.toHaveBeenCalled()
    fireEvent.click(screen.getByRole('button', { name: 'Quitter sans enregistrer' }))
    await waitFor(() => expect(window.location.pathname).toBe('/liste'))
    await waitFor(() => expect(seen).toHaveBeenCalledOnce())
    window.removeEventListener('popstate', seen)
  })

  it('ne retient personne sans saisie', async () => {
    window.history.pushState({}, '', '/a')
    window.history.pushState({}, '', '/b')
    render(<UnsavedGuard dirty={false} />)
    act(() => window.history.back())
    await waitFor(() => expect(window.location.pathname).toBe('/a'))
    expect(screen.queryByText('Quitter sans enregistrer ?')).toBeNull()
  })
})

describe('SearchFilter', () => {
  it('garde la frappe quand la réponse arrive, et suit « Tout effacer »', () => {
    vi.spyOn(router, 'get').mockImplementation(() => undefined as never)
    const { rerender } = render(<SearchFilter value="" />)
    const field = screen.getByRole('searchbox') as HTMLInputElement
    field.focus()
    fireEvent.change(field, { target: { value: 'fam' } })
    fireEvent.keyDown(field, { key: 'Enter' })
    fireEvent.change(field, { target: { value: 'fami' } })
    rerender(<SearchFilter value="fam" />)
    expect(field.value).toBe('fami')
    fireEvent.keyDown(field, { key: 'Enter' })
    expect(router.get).toHaveBeenCalledTimes(2)
    rerender(<SearchFilter value="fami" />)
    rerender(<SearchFilter value="" />)
    expect(field.value).toBe('')
  })
})

describe('MoneyField', () => {
  it('dit qu’il ne lit pas le montant, et se tait dès qu’on corrige', () => {
    render(<MoneyField label="Montant" />)
    const field = screen.getByLabelText('Montant')
    fireEvent.change(field, { target: { value: 'douze' } })
    fireEvent.blur(field)
    expect(screen.getByText(/Je ne lis pas ce montant/)).toBeTruthy()
    fireEvent.change(field, { target: { value: '1.200' } })
    fireEvent.blur(field)
    expect(screen.queryByText(/Je ne lis pas ce montant/)).toBeNull()
  })
})
