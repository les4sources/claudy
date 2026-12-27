import { router } from '@inertiajs/react'
import { fireEvent, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import { renderPage } from '../../../test/render_page'
import Show, { type Props } from './show'

const props: Props = {
  guide: null as unknown as Props['guide'],
  report: {
    reference: 'DV-202611-1',
    consignor: 'Eline',
    period: 'novembre 2026',
    status: { kind: 'todo', label: 'Déclaré' },
    editable: true,
    sheetNumbers: null,
    frozenOn: null,
    settledOn: null,
    commissionPercent: 20,
    grossCents: 5_600,
    commissionCents: 1_120,
    netCents: 4_480,
    settlement: 'Virement des 4 Sources',
    iban: null,
    entryUrl: null,
  },
  lines: [
    { id: 1, label: 'Bougie', quantity: 4, unitPriceCents: 1_200, amountCents: 4_800 },
    { id: 2, label: 'Savon', quantity: 1, unitPriceCents: 800, amountCents: 800 },
  ],
  bank: { declaredCents: 5_600, receivedCents: 5_600, cashCents: 0, gapCents: 0, transfers: [] },
  invoicing: null,
  step: { kind: 'verify' },
  urls: { index: '/i', self: '/finance/consignments/1', verify: '/verify', settle: '/settle', repost: '/repost', payables: '/payables' },
}

const save = () => fireEvent.click(screen.getByRole('button', { name: 'Enregistrer les corrections' }))

describe('un relevé de dépôt-vente', () => {
  afterEach(() => vi.restoreAllMocks())

  it('envoie les ventes corrigées et retire celles qu’on coche', () => {
    const patch = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(Show, props)
    fireEvent.change(screen.getAllByLabelText('Prix unitaire')[0], { target: { value: '12,50' } })
    fireEvent.click(screen.getByLabelText('Retirer Savon'))
    save()

    expect(patch).toHaveBeenCalledWith(
      '/finance/consignments/1',
      {
        consignment_report: {
          consignment_report_lines_attributes: { 0: { id: 1, label: 'Bougie', quantity: '4', unit_price: '12,50' }, 1: { id: 2, _destroy: '1' } },
        },
      },
      expect.anything(),
    )
  })

  it('retient un prix qui ne se lit pas', () => {
    const patch = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(Show, props)
    fireEvent.change(screen.getAllByLabelText('Prix unitaire')[0], { target: { value: 'douze' } })
    save()

    expect(patch).not.toHaveBeenCalled()
    expect(screen.getByText(/Un prix manque/)).toBeTruthy()
  })

  it('ne propose qu’un geste à la fois', () => {
    renderPage(Show, { ...props, report: { ...props.report, editable: false }, step: { kind: 'repost', code: '619105', entity: 'Fondation' } })
    expect(screen.getByRole('button', { name: 'Repasser l’écriture' })).toBeTruthy()
    expect(screen.queryByRole('button', { name: 'Régler par virement' })).toBeNull()
  })
})
