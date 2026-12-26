import { screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { renderPage } from '../../../test/render_page'
import Show, { type Props } from './show'

const props: Props = {
  deadline: {
    id: 1,
    title: 'Précompte immobilier 2026',
    entity: 'Fondation',
    date: '10 janvier 2027',
    late: false,
    open: true,
    timing: 'dans 15 j',
    payment: 'Facture à encoder',
    status: { kind: 'wait', label: 'À faire' },
    url: '/e/1',
    encodeUrl: '/factures/new',
    startUrl: '/e/1/start',
    doneUrl: null,
    dueOn: '2027-01-10',
    note: '',
    settledByInvoice: false,
    subtitle: 'Fondation · chaque année',
    proof: null,
  },
  invoice: null,
  invoices: [],
  rule: { title: 'Précompte immobilier', frequency: 'Chaque année', instructions: null, recipients: null },
  urls: { index: '/e', obligation: '/o/1', update: '/e/1', reopen: '/e/1/reopen', notApplicable: '/e/1/close', payables: '/a-payer' },
}

describe('Une échéance', () => {
  it('de paiement ne se coche pas : elle attend sa facture', () => {
    renderPage(Show, props)
    expect(screen.queryByRole('button', { name: 'Fait' })).toBeNull()
    expect(screen.getByRole('link', { name: 'Encoder la facture' }).getAttribute('href')).toBe('/factures/new')
    expect(screen.getByRole('button', { name: 'Sans objet' })).toBeTruthy()
  })

  it('liée à une facture se fait par elle : aucun geste, sauf la détacher', () => {
    renderPage(Show, { ...props, invoice: { supplier: 'SPF', totalCents: 123400, paid: false, status: 'Facture à payer', url: '/f/1' } })
    expect(screen.queryByRole('button', { name: 'Sans objet' })).toBeNull()
    expect(screen.getByRole('button', { name: 'Détacher' })).toBeTruthy()
  })

  it('close à la main se rouvre, soldée par sa facture non', () => {
    const closed = { ...props.deadline, open: false, startUrl: null }
    const { unmount } = renderPage(Show, { ...props, deadline: closed })
    expect(screen.getByRole('button', { name: 'Rouvrir' })).toBeTruthy()
    unmount()
    renderPage(Show, { ...props, deadline: { ...closed, settledByInvoice: true } })
    expect(screen.queryByRole('button', { name: 'Rouvrir' })).toBeNull()
  })
})
