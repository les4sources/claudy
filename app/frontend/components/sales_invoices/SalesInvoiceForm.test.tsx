import { router } from '@inertiajs/react'
import { fireEvent, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import { renderPage } from '../../test/render_page'
import { SalesInvoiceForm, type SalesInvoiceFormProps } from './SalesInvoiceForm'

const props: SalesInvoiceFormProps = {
  invoice: {
    id: 5,
    title: 'Facture 2026-047',
    kind: 'invoice',
    thirdPartyId: '1',
    creditedInvoiceId: '',
    legalEntityId: '2',
    number: '2026-047',
    totalCents: 12_100,
    issuedOn: '2026-12-01',
    notes: '',
    posted: true,
    lines: [{ id: 8, accountId: '705', teamId: '', label: 'Animation', amountCents: 10_000, vatRate: '21' }],
    document: null,
  },
  choices: {
    kinds: [
      { value: 'invoice', label: 'Facture' },
      { value: 'credit_note', label: 'Note de crédit' },
    ],
    thirdParties: [{ value: '1', label: 'Commune d’Yvoir' }],
    accounts: [{ value: '705', label: '705000 Prestations' }],
    teams: [],
    vatRates: [
      { value: '21', label: '21 %' },
      { value: '0', label: '0 %' },
    ],
    creditable: [],
    entities: [
      { value: '1', label: 'Fondation', vatSubject: false },
      { value: '2', label: 'SRL', vatSubject: true },
    ],
  },
  newThirdPartyUrl: '/finance/tiers/new',
  url: '/finance/sales/5',
  cancelUrl: '/finance/sales/5',
}

const save = () => fireEvent.click(screen.getByRole('button', { name: 'Enregistrer' }))

describe('SalesInvoiceForm', () => {
  afterEach(() => vi.restoreAllMocks())

  it('repasse les lignes à 0 % quand la structure n’est pas assujettie', () => {
    const patch = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(SalesInvoiceForm, props)
    fireEvent.click(screen.getByRole('radio', { name: 'Fondation' }))
    save()

    const sent = (patch.mock.calls[0] as unknown as [string, { sales_invoice: Record<string, unknown> }])[1].sales_invoice
    expect(sent).toMatchObject({ legal_entity_id: '1', total: '121', sales_invoice_lines_attributes: { 0: { id: 8, vat_rate: '0' } } })
  })

  it('dit ce qui manque sans rien envoyer', () => {
    const patch = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(SalesInvoiceForm, { ...props, invoice: { ...props.invoice, thirdPartyId: '', totalCents: null } })
    save()

    expect(patch).not.toHaveBeenCalled()
    expect(screen.getAllByText(/Choisis le client/).length).toBeGreaterThan(0)
    expect(screen.getAllByText(/Tape le montant total/).length).toBeGreaterThan(0)
  })
})
