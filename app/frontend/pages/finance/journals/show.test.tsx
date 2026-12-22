import { screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { renderPage } from '../../../test/render_page'
import Show, { type Props } from './show'

const props: Props = {
  guide: null,
  years: [{ label: '2026', href: '#', current: true }],
  entityName: 'Fondation Les 4 Sources',
  yearLabel: '2026',
  label: 'Banque · Triodos',
  months: [{ label: 'Toute l’année', href: '#', current: true, count: 1 }],
  query: '',
  entries: [
    {
      id: 1,
      dateLabel: '15 juin 2026',
      reference: 'Banque 2026/1',
      label: 'Luminus',
      url: '/finance/ecritures/1',
      lines: [
        { id: 1, accountCode: '550000', accountName: 'Triodos', thirdParty: null, label: null, debitCents: 0, creditCents: 4500 },
        { id: 2, accountCode: '612000', accountName: 'Énergie', thirdParty: 'Luminus SA', label: null, debitCents: 4500, creditCents: 0 },
      ],
    },
  ],
  totalCount: 1,
  totalCents: 4500,
  page: 1,
  pages: 1,
  perPage: 50,
  indexUrl: '/finance/journaux',
}

describe('Un journal', () => {
  it('ne dit la pièce que sur la première ligne de l’écriture', () => {
    renderPage(Show, props)

    expect(screen.getAllByRole('link', { name: 'Banque 2026/1' })).toHaveLength(1)
    expect(screen.getByText('612000')).toBeTruthy()
    expect(screen.getByText('Total, 1 écriture')).toBeTruthy()
  })

  it('le dit quand rien ne correspond', () => {
    renderPage(Show, { ...props, query: 'pain', entries: [], totalCount: 0, totalCents: 0 })

    expect(screen.getByText('Aucune écriture')).toBeTruthy()
  })
})
