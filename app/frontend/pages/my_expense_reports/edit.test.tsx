import { router } from '@inertiajs/react'
import { fireEvent, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import { renderPage } from '../../test/render_page'
import Edit, { type Props } from './edit'

const props: Props = {
  report: {
    id: 9,
    title: 'Note de frais n° 9',
    mileage: false,
    beneficiary: 'Malau',
    humanId: '4',
    legalEntityId: '1',
    submittedOn: '2026-10-10',
    notes: '',
    lines: [
      { id: 21, spentOn: '2026-10-08', label: 'Visserie', supplierName: '', amount: '87,40', distance: '', rateCents: null, teamId: '', docKind: '', receiptOnPaper: true, receipt: null },
    ],
  },
  options: { entities: [{ value: '1', label: 'Fondation' }], teams: [], docKinds: [] },
  rateCents: 43,
  today: '2026-10-10',
  url: '/mes-notes-de-frais/9',
  indexUrl: '/mes-notes-de-frais',
}

const save = () => fireEvent.click(screen.getByRole('button', { name: 'Enregistrer la note' }))

describe('Modifier ma note de frais', () => {
  afterEach(() => vi.restoreAllMocks())

  it('n’envoie pas un montant illisible ni une ligne sans libellé', () => {
    const patch = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(Edit, props)
    fireEvent.change(screen.getByLabelText('Dépense'), { target: { value: '' } })
    fireEvent.change(screen.getByLabelText('Montant'), { target: { value: 'dix' } })
    save()

    expect(patch).not.toHaveBeenCalled()
    expect(screen.getAllByText(/Dis ce que tu as acheté/).length).toBeGreaterThan(0)
  })

  it('envoie la ligne retirée à la fin, marquée à supprimer', () => {
    const patch = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(Edit, props)
    fireEvent.click(screen.getByRole('button', { name: 'Dupliquer : Dépense 1' }))
    fireEvent.click(screen.getByRole('button', { name: 'Retirer : Dépense 1' }))
    save()

    expect(patch).toHaveBeenCalledOnce()
    const [url, data] = patch.mock.calls[0] as unknown as [string, { expense_report: { expense_lines_attributes: Record<string, Record<string, unknown>> } }]
    expect(url).toBe('/mes-notes-de-frais/9')
    const lines = data.expense_report.expense_lines_attributes
    expect(Object.keys(lines)).toEqual(['0', '1'])
    expect(lines[0]).toMatchObject({ label: 'Visserie' })
    expect(lines[0]).not.toHaveProperty('id')
    expect(lines[1]).toEqual({ id: 21, _destroy: '1' })
  })
})
