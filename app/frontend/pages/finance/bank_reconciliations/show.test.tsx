import { screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { renderPage } from '../../../test/render_page'
import Show, { type Props, type Row } from './show'

const row: Row = {
  accountId: 1,
  code: '550000',
  name: 'Triodos',
  cashAccounts: ['Fondation — Triodos'],
  kind: 'bank',
  anchor: { dateLabel: '17 décembre 2026', source: 'relevé n°000/2026', covered: false },
  bankCents: 504000,
  ledgerCents: 500000,
  differenceCents: 4000,
  reconciled: false,
  unpostedCents: 4000,
  unpostedCount: 1,
  unpostedUrl: '/finance/cash_entries',
  bankStartCents: 500000,
  bankStartLabel: '31 décembre 2025',
  openingCents: 500000,
  openingGapCents: 0,
  others: [],
  othersCents: 0,
  mismatchCents: 0,
  unexplainedCents: 0,
  earlierUnpostedCount: 0,
  ledgerUrl: '/finance/ledger',
  details: { bank: [{ label: 'Triodos', cents: 504000 }], ledger: '/grand-livre', yearLines: '/lignes', unposted: '/non-passees', opening: '/ouverture', mismatches: [] },
}

const props: Props = {
  guide: null,
  entities: [{ label: 'Fondation Les 4 Sources', href: '#', current: true }],
  legalEntityId: 1,
  date: '2026-12-31',
  dateLabel: '31 décembre 2026',
  quickDates: [],
  fiscalYear: '2026',
  startLabel: '1 janvier 2026',
  rows: [row],
  url: '/finance/rapprochement-bancaire',
}

describe('Rapprochement bancaire', () => {
  it('dit l’écart et de quoi il est fait', () => {
    renderPage(Show, props)

    expect(screen.getByText('Écart de 40,00 €')).toBeTruthy()
    expect(screen.getByText(/pas encore au grand livre \(1 ligne depuis le 1 janvier 2026\)/)).toBeTruthy()
    expect(screen.getByText(/Le dernier relevé date du 17 décembre 2026/)).toBeTruthy()
  })

  it('dit rapproché quand il n’y a plus d’écart', () => {
    renderPage(Show, { ...props, rows: [{ ...row, bankCents: 500000, differenceCents: 0, reconciled: true, unpostedCount: 0, unpostedCents: 0, anchor: { ...row.anchor!, covered: true } }] })

    expect(screen.getByText('Rapproché')).toBeTruthy()
    expect(screen.queryByText(/pas encore au grand livre/)).toBeNull()
  })
})
