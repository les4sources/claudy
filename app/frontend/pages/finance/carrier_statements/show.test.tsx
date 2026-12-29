import { router } from '@inertiajs/react'
import { fireEvent, screen, within } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import { renderPage } from '../../../test/render_page'
import Show, { type Props } from './show'

const props: Props = {
  guide: null as unknown as Props['guide'],
  statement: {
    person: 'Sébastien',
    title: 'Relevé d’activités',
    period: '1 novembre 2026 — 30 novembre 2026',
    reference: 'ACT-2-202611',
    status: { kind: 'wait', label: 'Brouillon' },
    stage: 'draft',
    totalCents: 6_000,
    netCents: 6_000,
    vat: null,
    remainingCents: 6_000,
    sentOn: null,
    recipientEmail: null,
    payee: null,
    settled: false,
  },
  lines: [{ id: 4, date: '3 novembre 2026', label: 'Initiation vannerie', feeCents: 6_000, sourceUrl: '/b/1', url: '/finance/carrier_statements/2/lines/4' }],
  payments: [],
  candidates: [],
  repost: null,
  reopen: null,
  urls: { index: '/i', self: '/finance/carrier_statements/2', issue: '/issue', pay: '/pay', payables: '/payables', publicPage: null },
}

describe('le relevé d’un porteur', () => {
  afterEach(() => vi.restoreAllMocks())

  it('n’envoie une rémunération corrigée que si elle se lit', () => {
    const patch = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(Show, props)
    const fee = screen.getByLabelText('Rémunération de Initiation vannerie')
    const submit = screen.getByRole('button', { name: 'Corriger' })

    fireEvent.change(fee, { target: { value: 'beaucoup' } })
    fireEvent.click(submit)
    expect(patch).not.toHaveBeenCalled()

    fireEvent.change(fee, { target: { value: '1 065,50' } })
    fireEvent.click(submit)
    expect(patch).toHaveBeenCalledWith('/finance/carrier_statements/2/lines/4', { fee: '1065,50' }, expect.anything())
  })

  it('dit ce que « Ne pas payer » veut dire avant de retirer la ligne', () => {
    const visit = vi.spyOn(router, 'visit').mockImplementation(() => {})
    renderPage(Show, props)
    fireEvent.click(screen.getByRole('button', { name: 'Ne pas payer' }))
    const dialog = screen.getByRole('dialog', { name: 'Ne pas payer cette prestation ?' })
    expect(within(dialog).getByText(/ne reviendra sur aucun relevé/)).toBeTruthy()

    fireEvent.click(within(dialog).getByRole('button', { name: 'Ne pas payer' }))
    expect(visit).toHaveBeenCalledWith('/finance/carrier_statements/2/lines/4', expect.objectContaining({ method: 'delete', data: { pay: '0' } }))
  })

  it('ne propose « Déjà payé ? » et la réouverture que sur un relevé émis', () => {
    renderPage(Show, {
      ...props,
      statement: { ...props.statement, stage: 'issued', status: { kind: 'todo', label: 'Émis' } },
      candidates: [{ value: '9', label: '4 novembre 2026 · 60 € · Seb' }],
      reopen: { refusal: 'Un virement est déjà rapproché.', url: '/reopen' },
    })
    expect(screen.getByRole('button', { name: 'Rapprocher' })).toBeTruthy()
    expect(screen.getByText(/Un virement est déjà rapproché/)).toBeTruthy()
    expect(screen.queryByRole('button', { name: 'Corriger' })).toBeNull()
  })
})
