import { fireEvent, screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { renderPage } from '../../test/render_page'
import { euros } from './money'
import Show, { type Props, type Sums } from './show'

const sums = (overrides: Partial<Sums> = {}): Sums => ({
  paidCents: 0,
  issuedCents: 0,
  draftCents: 0,
  pendingCents: 0,
  toConfirmCents: 0,
  toConfirmCount: 0,
  owedCents: 0,
  totalCents: 0,
  prestations: 0,
  missingFee: 0,
  ...overrides,
})

const props: Props = {
  year: 2026,
  previousYear: 2025,
  nextYear: 2027,
  totals: sums({ paidCents: 36000, issuedCents: 68000, pendingCents: 8000, owedCents: 76000, totalCents: 112000, prestations: 14, toConfirmCount: 1, toConfirmCents: 4000 }),
  months: [{ label: 'Mai', ...sums({ paidCents: 36000, totalCents: 36000 }) }],
  carriers: [
    {
      id: 1,
      name: 'Olivier',
      payee: 'SPRL Domaine d’Ahinvaux',
      sums: sums({ issuedCents: 68000, pendingCents: 8000, owedCents: 76000, totalCents: 76000, prestations: 9 }),
      statements: [
        {
          id: 8,
          reference: 'ACT-8-202601',
          period: '1 janvier 2026 — 30 septembre 2026',
          state: 'issued',
          prestations: 8,
          yearCents: 68000,
          totalCents: 68000,
          remainingCents: 68000,
          payee: 'SPRL Domaine d’Ahinvaux',
          url: '/finance/carrier_statements/8',
        },
      ],
      unreported: [{ id: '99', date: '12 nov.', label: 'Grimpe dans les arbres', feeCents: 8000, state: 'pending' }],
    },
    {
      id: 2,
      name: 'Béné',
      payee: null,
      sums: sums({ paidCents: 36000, totalCents: 36000, prestations: 5 }),
      statements: [],
      unreported: [],
    },
  ],
  statementsUrl: '/finance/carrier_statements',
  outcomesUrl: '/experience_bookings/outcomes',
}

describe('Reporting des porteurs', () => {
  it('dit ce qui est payé et ce qui reste dû sur l’année', () => {
    renderPage(Show, props)

    expect(screen.getByRole('heading', { level: 1, name: /Porteurs d'activité · 2026/ })).toBeTruthy()
    expect(screen.getByText(/encore dus/).textContent).toContain(`${euros(76000)} encore dus.`)
    expect(screen.getByRole('button', { name: 'Olivier' })).toBeTruthy()
    expect(screen.getByRole('link', { name: '2025' }).getAttribute('href')).toBe('?year=2025')
  })

  it('déplie un porteur : ses relevés et ce qui n’est pas encore relevé', () => {
    renderPage(Show, props)

    expect(screen.queryByText('ACT-8-202601')).toBeNull()
    fireEvent.click(screen.getByRole('button', { name: 'Olivier' }))

    expect(screen.getByRole('link', { name: 'ACT-8-202601' }).getAttribute('href')).toBe('/finance/carrier_statements/8')
    expect(screen.getByText('Grimpe dans les arbres')).toBeTruthy()
    expect(screen.getAllByText('Pas encore relevé').length).toBeGreaterThan(0)
  })

  it('reste lisible sur une année vide', () => {
    renderPage(Show, { ...props, totals: sums(), carriers: [], months: [] })

    expect(screen.getByText('Aucune prestation de porteur en 2026.')).toBeTruthy()
  })
})
