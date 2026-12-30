import { fireEvent, screen, within } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { renderPage } from '../../../test/render_page'
import Index, { type Props } from './index'

const account = (id: number, code: string, changes: Partial<Props['accounts'][number]> = {}): Props['accounts'][number] => ({
  id,
  code,
  name: `Compte ${id}`,
  natureLabel: 'Charge',
  reconcilable: false,
  longTerm: false,
  active: true,
  editUrl: '#',
  activationUrl: '#',
  entriesCount: 0,
  ledgerUrl: '/finance/ledger',
  lastLabel: null,
  lastLedgerUrl: null,
  stillUsedBy: [],
  ...changes,
})

const props: Props = {
  guide: null,
  year: 2026,
  years: [{ label: '2026', href: '#', current: true }],
  classes: [{ label: 'Toutes les classes', href: '#', current: true }],
  filters: [{ label: 'Tous', href: '#', current: true, count: 3 }],
  classEmpty: false,
  accounts: [account(1, '613100'), account(2, '440000', { entriesCount: 12 }), account(3, '411000', { stillUsedBy: ['écritures automatiques de Claudy'] })],
  sort: { key: 'code', direction: 'asc', urls: [] },
  urls: { new: '#' },
}

const row = (code: string) => within(screen.getByText(code).closest('tr') as HTMLElement)

describe('Plan comptable', () => {
  it('ouvre les écritures comptées, et dit qu’un compte n’a jamais servi', () => {
    renderPage(Index, props)
    expect(row('440000').getByRole('link', { name: '12 écritures en 2026 au 440000' }).getAttribute('href')).toBe('/finance/ledger')
    expect(row('613100').getByText('Jamais')).toBeTruthy()
  })

  it('prévient avant de désactiver un compte qui sert encore', () => {
    renderPage(Index, props)
    fireEvent.click(row('411000').getByRole('button', { name: 'Désactiver' }))
    expect(screen.getByText(/Il sert encore : écritures automatiques de Claudy/)).toBeTruthy()
  })
})
