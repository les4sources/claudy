import { fireEvent, render, screen, within } from '@testing-library/react'
import { expect, test } from 'vitest'

import VatCost, { type Props } from '../../pages/finance/situation/vat_cost'
import { renderPage } from '../../test/render_page'
import { MoneyFlow } from './MoneyFlow'

const amounts = { revenueCents: 12_000, costsCents: 2_000, feeCents: 7_000, vatCents: 1_470, beforeCents: 3_000, afterCents: 1_530 }
const group = { netCents: 0, vatCents: 0, linkedVatCents: 0, openVatCents: 0, rows: [] }
const props: Props = {
  year: 2026,
  previousYear: 2025,
  nextYear: 2027,
  rate: 21,
  kinds: [
    {
      key: 'events',
      label: 'Activités de l’agenda',
      text: 'Les stages.',
      unit: 'événement',
      count: 1,
      note: null,
      ...amounts,
      items: [{ key: 'e1', date: '2 mai', label: 'Initiation', person: 'Camille', throughCompany: true, ...amounts }],
    },
  ],
  totals: amounts,
  rules: [],
  sources: { rows: [{ key: 'events', label: 'Agenda', note: null, vatCents: 1_470, invoicedCents: 470, upcomingCents: 1_000 }], vatCents: 1_470, invoicedCents: 470, upcomingCents: 1_000 },
  leads: [{ key: 'unit', label: 'Unité TVA', text: 'Une seule structure.', check: 'Les liens.', gainCents: 5_000 }],
  invoices: { totalVatCents: 5_000, lastDate: null, groups: { bakery: group, activities: group, others: group } },
}

test('sans la TVA, sa part revient aux 4 Sources', () => {
  const { rerender } = render(<MoneyFlow label="Stage" amounts={amounts} withVat exact />)
  expect(screen.getByRole('img').getAttribute('aria-label')).toMatch(/TVA, versée à l’État 14,70.*Les 4 Sources 15,30/)
  rerender(<MoneyFlow label="Stage" amounts={amounts} withVat={false} exact />)
  expect(screen.getByRole('img').getAttribute('aria-label')).not.toMatch(/TVA/)
  expect(screen.getByRole('img').getAttribute('aria-label')).toMatch(/Les 4 Sources 30,00/)
})

test('une sorte d’activité ouvre ses prestations', async () => {
  renderPage(VatCost, props)
  fireEvent.click(await screen.findByLabelText('Sans la TVA'))
  expect(screen.getByRole('img').getAttribute('aria-label')).not.toMatch(/TVA/)
  fireEvent.click(screen.getByRole('button', { name: 'Activités de l’agenda' }))
  expect(within(screen.getByRole('dialog')).getByText('Initiation')).toBeTruthy()
})

test('les pistes disent leur gain au plus et ce qu’il faut vérifier', () => {
  renderPage(VatCost, props)
  const table = screen.getByRole('table', { name: 'Pistes à étudier' })
  expect(within(table).getByText('Les liens.')).toBeTruthy()
  expect(table.textContent).toMatch(/50,00/)
})
