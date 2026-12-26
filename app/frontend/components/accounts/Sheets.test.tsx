import { router } from '@inertiajs/react'
import { fireEvent, render, screen } from '@testing-library/react'
import { afterEach, expect, test, vi } from 'vitest'

import { renderPage } from '../../test/render_page'
import Encode, { type Props } from '../../pages/finance/paper_sheets/encode'
import { cellsPayload, columnTotals, readCell } from './encoding'
import { IssueCard } from './IssueCard'

afterEach(() => vi.restoreAllMocks())

const items = [
  { id: 1, name: 'Blonde', unit: 'pièce', priceCents: 210 },
  { id: 2, name: 'Jus', unit: 'pièce', priceCents: null },
]

test('une case se lit comme un nombre, avec virgule, négatif compris', () => {
  expect([readCell('1,5'), readCell('-2'), readCell(' 3 '), readCell(''), readCell('3x')]).toEqual([1.5, -2, 3, null, null])
})

test('le total suit le mode de saisie', () => {
  const values = { '7:1': '3', '7:2': '4', '8:1': '1,5' }
  expect(columnTotals(values, items, 'quantity')).toEqual({ 7: 630, 8: 315 })
  expect(columnTotals(values, items, 'amount')).toEqual({ 7: 700, 8: 150 })
})

test('partent les cases remplies et celles qu’on a vidées, jamais les verrouillées ni les vides d’origine', () => {
  const before = [
    { accountId: 7, itemId: 1, value: '3', locked: false },
    { accountId: 7, itemId: 2, value: '', locked: false },
    { accountId: 8, itemId: 1, value: '2', locked: true },
  ]
  expect(cellsPayload({ '7:1': '', '7:2': '', '8:1': '2', '8:2': '4' }, before)).toEqual({ 7: { 1: '' }, 8: { 2: '4' } })
})

const props: Props = {
  title: 'Bar, août 2026',
  channel: 'Bar',
  notes: null,
  photo: null,
  entryMode: 'quantity',
  accounts: [{ id: 7, name: 'Ada', code: 'SRC-0007' }, { id: 8, name: 'Lou', code: 'SRC-0008' }],
  items,
  cells: [],
  urls: { index: '/fiches', edit: '/fiches/1/edit', save: '/fiches/1/save', catalog: '/catalogue' },
}

test('dans la grille, Entrée descend la colonne du compte et le total suit', () => {
  const visit = vi.spyOn(router, 'visit').mockImplementation(() => undefined)
  renderPage(Encode, props)
  const cell = screen.getByLabelText('Blonde, Ada')

  fireEvent.change(cell, { target: { value: '3' } })
  fireEvent.keyDown(cell, { key: 'Enter' })
  expect(document.activeElement).toBe(screen.getByLabelText('Jus, Ada'))
  expect(screen.getAllByText(/6,30/).length).toBeGreaterThan(0)

  fireEvent.click(screen.getByRole('button', { name: 'Enregistrer la fiche' }))
  expect(visit.mock.calls[0][1]?.data).toEqual({ entry_mode: 'quantity', cells: { 7: { 1: '3' } } })
})

test('une case illisible bloque l’enregistrement au lieu d’effacer sa ligne', () => {
  renderPage(Encode, props)
  fireEvent.change(screen.getByLabelText('Blonde, Ada'), { target: { value: '3x' } })

  expect((screen.getByRole('button', { name: 'Enregistrer la fiche' }) as HTMLButtonElement).disabled).toBe(true)
  expect(screen.getByRole('status').textContent).toBe('1 case en rouge ne se lit pas comme un nombre.')
})

test('tous les comptes sont cochés d’office, et rien ne s’émet avant la fin du mois', () => {
  const visit = vi.spyOn(router, 'visit').mockImplementation(() => undefined)
  const candidates = [1, 2].map((id) => ({ id, name: `Compte ${id}`, code: `SRC-${id}`, balanceCents: 1500, barMissing: false, url: '#' }))
  const { rerender } = render(<IssueCard candidates={candidates} monthName="août 2026" opensOn={null} url="/emettre" />)

  fireEvent.click(screen.getByLabelText('Émettre pour Compte 2'))
  fireEvent.click(screen.getByRole('button', { name: 'Émettre 1 décompte' }))
  expect(visit.mock.calls[0][1]?.data).toEqual({ member_account_ids: [1] })

  rerender(<IssueCard candidates={candidates} monthName="août 2026" opensOn="1er septembre" url="/emettre" />)
  expect(screen.queryByRole('checkbox')).toBeNull()
})
