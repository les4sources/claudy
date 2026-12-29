import { router } from '@inertiajs/react'
import { fireEvent, render, screen } from '@testing-library/react'
import { afterEach, expect, test, vi } from 'vitest'

import { CreditCard } from './CreditCard'
import { SettlementDialog } from './EntryDialogs'
import { HouseholdForm } from './HouseholdForm'
import { Ledger } from './Ledger'
import type { LedgerEntry, LedgerGroup, Strip, StripCell } from './types'
import { YearStrip } from './YearStrip'

afterEach(() => vi.restoreAllMocks())

const cell = (change: Partial<StripCell>): StripCell => ({
  state: 'rien', shape: 'off', label: 'Rien', month: 'juin 2026', amountCents: null, remainingCents: null, settledShare: null, url: null, ...change,
})

test('la frise dit le statut de chaque mois et ouvre son détail', () => {
  const strip: Strip = {
    year: 2026,
    previous: null,
    next: null,
    months: [{ label: 'juin', current: false }, { label: 'juillet', current: true }],
    rows: [{
      flow: 'bar',
      label: 'Bar',
      cells: [
        cell({}),
        cell({ state: 'en_attente', shape: 'todo', label: 'En attente', month: 'juillet 2026', amountCents: 8842, remainingCents: 8842, settledShare: 0, url: '/mois/bar/2026-07' }),
      ],
    }],
    legend: [],
  }
  const onOpen = vi.fn()
  render(<YearStrip strip={strip} onOpen={onOpen} />)

  fireEvent.click(screen.getByRole('link', { name: /^Bar, juillet 2026 : En attente, reste 88,42/ }))
  expect(onOpen).toHaveBeenCalledWith('/mois/bar/2026-07')
  expect(screen.getByRole('img', { name: 'Bar, juin 2026 : Rien' })).toBeTruthy()
})

test('le grand livre se déplie, et une écriture verrouillée ne se supprime pas', () => {
  const entry = (id: number, change: Partial<LedgerEntry>): LedgerEntry => ({
    id, date: '3 juillet 2026', label: 'Moinette', detail: null, amountCents: 400, locked: false, url: `/ecritures/${id}`, ...change,
  })
  const group: LedgerGroup = {
    key: 'bar-2026-07', period: 'Juillet 2026', label: 'Bar', channel: 'Bar', communication: null, amountCents: 650,
    entries: [entry(1, {}), entry(2, { label: 'Chips', amountCents: 250, locked: true })],
  }
  render(<Ledger groups={[group]} />)

  expect(screen.queryByText('Moinette')).toBeNull()
  fireEvent.click(screen.getByRole('button', { name: 'Bar' }))
  expect(screen.getByText('Moinette')).toBeTruthy()
  expect(screen.getByText('verrouillée')).toBeTruthy()
  expect(screen.getAllByRole('button', { name: /Supprimer/ })).toHaveLength(1)
})

test('un règlement est un montant positif', () => {
  const post = vi.spyOn(router, 'visit').mockImplementation(() => undefined)
  const choices = { flows: [{ value: 'charges', label: 'Charges' }], methods: [{ value: 'bank_transfer', label: 'Virement' }], channels: [{ value: 'bank', label: 'Banque' }] }
  render(<SettlementDialog open onClose={() => {}} url="/reglements" today="2026-12-26" choices={choices} code="SRC-0001" />)

  fireEvent.change(screen.getByLabelText(/^Montant/), { target: { value: '-50' } })
  fireEvent.click(screen.getByRole('button', { name: 'Enregistrer' }))
  expect(screen.getByText('Un règlement est un montant positif.')).toBeTruthy()
  expect(post).not.toHaveBeenCalled()
})

test('une ligne vierge attend, datée de l’arrivée du ménage, et le bouton en ajoute', () => {
  render(
    <HouseholdForm
      household={{ name: 'Famille Exemple', kind: 'resident', movedInOn: '2023-04-01', movedOutOn: '', notes: '', members: [] }}
      today="2026-12-26"
      kinds={[{ value: 'resident', label: 'Habitant' }]}
      memberKinds={[{ value: 'adult', label: 'Adulte' }]}
      urls={{ index: '/menages', accounts: '/comptes', show: '/menages/1' }}
    />,
  )

  const since = () => screen.getAllByLabelText('Depuis').map((field) => (field as HTMLInputElement).value)
  expect(since()).toEqual(['2023-04-01'])
  fireEvent.click(screen.getByRole('button', { name: 'Ajouter une personne' }))
  expect(since()).toEqual(['2023-04-01', '2023-04-01'])
})

test('ce qui est en sa faveur se détaille, versement par versement, moins ce qui reste dû', () => {
  render(
    <CreditCard
      account={{ id: 1, name: 'Chevêche', code: 'SRC-0001', kind: 'household', anchor: 'Ménage', active: true, balanceCents: -7500, url: '/comptes/1' }}
      credits={[{
        label: 'Charges',
        amountCents: 10000,
        lines: [
          { key: '0-1', date: '3 novembre 2026', label: 'Règlement — Virement', communication: 'Frais de novembre', amountCents: 2500, paidCents: 7500 },
          { key: '1-2', date: '3 décembre 2026', label: 'Règlement — Virement', communication: null, amountCents: 7500, paidCents: 7500 },
        ],
      }]}
      dueCents={2500}
    />,
  )

  expect(screen.getByText('Frais de novembre')).toBeTruthy()
  expect(screen.getAllByText(/^reste de/)).toHaveLength(1)
  expect(screen.getByText('Règlement — Virement')).toBeTruthy()
  expect(screen.getByText('Moins ce qui reste à régler')).toBeTruthy()
})
