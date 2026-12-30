import { fireEvent, screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { renderPage } from '../../../test/render_page'
import Index, { type Props, type Row } from './index'

const detail = { title: '', rows: [] }
const row = (id: number, cents: number, more: Partial<Row> = {}): Row => ({
  id,
  lineIds: [id],
  title: `Ligne ${id}`,
  dateLabel: '30 janvier 2026',
  place: 'Caisse',
  state: 'Sorti de la caisse, pas revenu',
  who: null,
  url: '#',
  cents,
  detail,
  how: null,
  others: [],
  initialCents: cents,
  lettering: null,
  previousUrl: null,
  leads: [],
  ...more,
})
const total = { cents: 0, count: 0, detail }
const base: NonNullable<Props['screen']> = {
  codes: ['580000'],
  balance: { cents: 1000, detail: null },
  totals: { cash: total, out: total, in: total, carried: total },
  cashRows: [
    row(1, 5000, { who: 'Camille', how: 'Rendu en partie', initialCents: 10000, others: [{ id: 9, label: 'Rendu', dateLabel: '31 janvier 2026', place: 'Triodos', cents: -5000, url: '#' }] }),
    row(2, 3000, { who: 'Camille' }),
  ],
  otherRows: [row(3, -7000, { leads: [{ id: 4, label: 'Retrait', dateLabel: '1 mars 2026', place: 'Triodos', url: '#', state: 'à affecter' }] })],
  carriedRows: [],
  matched: [],
  matchedCount: 0,
}
const props: Props = { guide: null, entities: [], dates: [], dateLabel: '31 décembre 2026', screen: base, pointUrl: '/point' }

describe('Virements internes', () => {
  it('dit qui doit combien à la caisse, ce qui est déjà rendu, et la piste', () => {
    renderPage(Index, props)

    expect(screen.getByText(/^Camille · 80,00/)).toBeTruthy()
    expect(screen.getByText(/Rendu en partie : 100,00.*50,00.*le 31 janvier 2026/)).toBeTruthy()
    expect(screen.getByRole('link', { name: 'Retrait' })).toBeTruthy()
  })

  it('ne pointe ensemble qu’un départ et une arrivée, et dit ce qui restera', () => {
    renderPage(Index, props)
    fireEvent.click(screen.getByRole('checkbox', { name: /Ligne 1/ }))
    expect((screen.getByRole('button', { name: 'Pointer ensemble' }) as HTMLButtonElement).disabled).toBe(true)

    fireEvent.click(screen.getByRole('checkbox', { name: /Ligne 3/ }))
    expect(screen.getByText(/Il restera -20,00|Il restera −20,00/)).toBeTruthy()
    expect((screen.getByRole('button', { name: 'Pointer ensemble' }) as HTMLButtonElement).disabled).toBe(false)
  })

  it('dit quand tout est arrivé', () => {
    renderPage(Index, { ...props, screen: { ...base, balance: { cents: 0, detail: null }, cashRows: [], otherRows: [] } })
    expect(screen.getByText('Tout est arrivé')).toBeTruthy()
  })
})
