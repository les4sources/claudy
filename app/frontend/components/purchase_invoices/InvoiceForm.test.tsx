import { router } from '@inertiajs/react'
import { fireEvent, screen, waitFor } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import { renderPage } from '../../test/render_page'
import { InvoiceForm, type InvoiceFormProps } from './InvoiceForm'

const props: InvoiceFormProps = {
  invoice: {
    id: 3,
    title: 'Voo · F-1',
    kind: 'invoice',
    creditedInvoiceId: '',
    thirdPartyId: '1',
    legalEntityId: '1',
    number: 'F-1',
    totalCents: 12_100,
    issuedOn: '2026-12-01',
    dueOn: '',
    paymentReference: '',
    amountsIncludeVat: false,
    lines: [{ id: 8, accountId: '614', teamId: '', label: 'Internet', amountCents: 10_000, vatRate: '21' }],
    settledVia: 'bank',
    settledOn: '2026-12-03',
    requiresValidation: false,
    validationTeamId: '',
    notes: '',
    document: null,
  },
  choices: {
    kinds: [
      { value: 'invoice', label: 'Facture' },
      { value: 'credit_note', label: 'Note de crédit' },
    ],
    suppliers: [{ value: '1', label: 'Voo' }],
    entities: [{ value: '1', label: 'Fondation' }],
    teams: [],
    accounts: [{ value: '614', label: '614000 Télécom' }],
    humans: [],
    vatRates: [
      { value: '21', label: '21 %' },
      { value: '6', label: '6 %' },
    ],
    creditable: [],
  },
  quickSupplierUrl: '/finance/tiers/quick',
  existing: null,
  url: '/finance/purchases/3',
  cancelUrl: '/finance/purchases/3',
}

const save = () => fireEvent.click(screen.getByRole('button', { name: 'Enregistrer' }))
const sent = (visit: ReturnType<typeof vi.spyOn>) => (visit.mock.calls[0] as unknown as [string, { purchase_invoice: Record<string, unknown> }])[1].purchase_invoice

describe('InvoiceForm', () => {
  afterEach(() => vi.restoreAllMocks())

  it('retire une ligne enregistrée et n’envoie pas une ligne laissée vide', () => {
    const visit = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(InvoiceForm, props)
    fireEvent.click(screen.getByRole('button', { name: 'Ajouter une ligne' }))
    fireEvent.click(screen.getByRole('button', { name: 'Retirer : Ligne 1' }))
    save()

    expect(sent(visit)).toMatchObject({ total_euros: '121', settled_via: 'bank', settled_on: '2026-12-03', purchase_invoice_lines_attributes: { 0: { id: 8, _destroy: '1' } } })
  })

  it('convertit les montants en TVA comprise, sans bouger la ventilation', () => {
    const visit = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(InvoiceForm, props)
    expect(screen.getByText('La ventilation couvre la facture.')).toBeTruthy()
    fireEvent.click(screen.getByLabelText('TVA comprise'))
    expect(screen.getByText('La ventilation couvre la facture.')).toBeTruthy()
    save()

    expect(sent(visit)).toMatchObject({ amounts_include_vat: '1', purchase_invoice_lines_attributes: { 0: { id: 8, entered_euros: '121', vat_rate: '21' } } })
  })

  it('une note de crédit ne déclare aucun règlement', () => {
    const visit = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(InvoiceForm, props)
    fireEvent.click(screen.getByLabelText('Note de crédit'))
    expect(screen.queryByText('Le règlement')).toBeNull()
    save()

    expect(sent(visit)).toMatchObject({ kind: 'credit_note', settled_via: '', settled_on: '' })
  })

  it('demande le compte d’une ligne qui a un montant', () => {
    const visit = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(InvoiceForm, { ...props, invoice: { ...props.invoice, lines: [{ ...props.invoice.lines[0], accountId: '' }] } })
    save()

    expect(visit).not.toHaveBeenCalled()
    expect(screen.getAllByText('Choisis le compte de charge de cette ligne.').length).toBeGreaterThan(0)
  })

  it('retire l’erreur d’un champ dès qu’on le corrige', () => {
    vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(InvoiceForm, { ...props, invoice: { ...props.invoice, totalCents: null } })
    save()
    expect(screen.getAllByText('Tape le montant total de la pièce.').length).toBeGreaterThan(0)
    fireEvent.change(screen.getByLabelText(/^Montant total/), { target: { value: '121' } })
    expect(screen.queryByText('Tape le montant total de la pièce.')).toBeNull()
  })

  it('crée un fournisseur sans quitter la facture, et le choisit', async () => {
    const visit = vi.spyOn(router, 'patch').mockImplementation(() => {})
    vi.stubGlobal('fetch', vi.fn(async () => new Response(JSON.stringify({ id: 9, name: 'Ferme de Grange' }), { status: 201 })))
    renderPage(InvoiceForm, props)
    fireEvent.click(screen.getByRole('button', { name: 'Nouveau fournisseur' }))
    fireEvent.change(screen.getByLabelText(/^Nom/), { target: { value: 'Ferme de Grange' } })
    fireEvent.click(screen.getByRole('button', { name: 'Créer le fournisseur' }))
    await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull())
    save()

    expect(sent(visit)).toMatchObject({ third_party_id: '9' })
    vi.unstubAllGlobals()
  })
})
