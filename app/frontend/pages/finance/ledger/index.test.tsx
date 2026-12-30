import { router } from '@inertiajs/react'
import { act, fireEvent, screen, within } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import { withMoved, type LedgerLine } from '../../../components/finance/ledger/types'
import { renderPage } from '../../../test/render_page'
import Index, { type Props } from './index'

const line = (id: number, change: Partial<LedgerLine> = {}): LedgerLine => ({
  id,
  entryId: id * 10,
  date: `2026-03-0${id}`,
  dateLabel: `${id} mars 2026`,
  reference: `Banque 2026/${id}`,
  url: `/finance/ecritures/${id * 10}`,
  label: `Virement ${id}`,
  thirdParty: null,
  team: null,
  debitCents: 0,
  creditCents: 1000 * id,
  balanceCents: -1000 * id,
  changeUrl: `/finance/ecritures/lignes/${id}`,
  ...change,
})

const props: Props = {
  guide: null,
  entities: [],
  period: { from: '2026-01-01', to: '2026-12-31', fromLabel: '1 janvier 2026', toLabel: '31 décembre 2026' },
  export: { state: 'no_entity', entityName: null, links: [] },
  filter: { accountId: '177', thirdPartyId: '' },
  accounts: [{ value: '177', label: '499000 Attente' }],
  targets: [
    { value: '177', label: '499000 Attente' },
    { value: '12', label: '601100 Achats buffets' },
  ],
  thirdParties: [],
  account: { id: 177, code: '499000', label: '499000 Attente', openingCents: 0, closingCents: -3000, detail: '/detail?comptes=177', lines: [line(1), line(2), line(3, { changeUrl: null })] },
  refusal: { reason: null, origin: null },
}

// Rails répond aussitôt aux données demandées à l'ouverture d'une fenêtre.
const answer = () => vi.spyOn(router, 'reload').mockImplementation((options) => void options?.onSuccess?.({} as never))

afterEach(() => vi.restoreAllMocks())

describe('Grand livre', () => {
  it('garde à sa place, grisée, la ligne partie, et la rend quand elle revient', () => {
    const moved = [{ line: line(2), account: { id: '12', label: '601100 Achats buffets' } }]

    expect(withMoved([line(1), line(3)], moved).map((row) => [row.line.id, row.moved?.id])).toEqual([[1, undefined], [2, '12'], [3, undefined]])
    expect(withMoved([line(1), line(2)], moved).map((row) => row.moved)).toEqual([null, null])
  })

  it('change le compte d’une ligne depuis une fenêtre', () => {
    const reload = answer()
    const visit = vi.spyOn(router, 'patch').mockImplementation((_url, _data, options) => void options?.onSuccess?.({ props: {} } as never))
    renderPage(Index, props)

    expect(screen.queryByRole('button', { name: /Virement 3/ })).toBeNull()
    fireEvent.click(screen.getByRole('button', { name: /Changer le compte 499000 : Virement 2/ }))
    expect(reload.mock.calls[0][0]).toMatchObject({ only: ['refusal'], data: { ligne: 2 } })

    const dialog = within(screen.getByRole('dialog', { name: 'Changer le compte' }))
    expect(dialog.getByRole('button', { name: 'Enregistrer' })).toHaveProperty('disabled', true)
    const field = dialog.getByRole('combobox', { name: /Nouveau compte/ })
    fireEvent.change(field, { target: { value: 'buffets' } })
    fireEvent.keyDown(field, { key: 'Enter' })
    fireEvent.submit(field.closest('form')!)

    expect(visit.mock.calls[0].slice(0, 2)).toEqual(['/finance/ecritures/lignes/2', { general_account_id: '12' }])
  })

  it('dit pourquoi une ligne ne change pas de compte', () => {
    answer()
    renderPage(Index, { ...props, refusal: { reason: 'Mars 2026 est arrêté.', origin: '/finance/cash_entries/4' } })
    fireEvent.click(screen.getByRole('button', { name: /Virement 1/ }))

    expect(screen.getByText('Mars 2026 est arrêté.')).toBeTruthy()
    expect(screen.queryByRole('button', { name: 'Enregistrer' })).toBeNull()
    expect(screen.getByRole('link', { name: 'Ouvrir la pièce' }).getAttribute('href')).toBe('/finance/cash_entries/4')
  })

  it('ouvre l’écriture dans une fenêtre', () => {
    const reload = answer()
    renderPage(Index, {
      ...props,
      entry: {
        id: 10, url: '/finance/ecritures/10', reference: 'Banque 2026/1', label: 'Virement 1', entity: 'Fondation', journal: 'Banque · Triodos',
        journalUrl: '#', dateLabel: '1 mars 2026', fiscalYear: '2026', locked: false, postedLabel: '1 mars 2026 à 10h00', author: null, totalCents: 1000,
        documents: [], origin: { label: 'Ligne de trésorerie · Triodos', url: '#' }, reversal: null, reversalOf: null,
        lines: [{ id: 1, accountCode: '499000', accountName: 'Attente', ledgerUrl: '#', label: null, thirdParty: null, team: null, analytic: null, lettering: null, debitCents: 0, creditCents: 1000 }],
      },
    })
    act(() => void fireEvent.click(screen.getByRole('link', { name: 'Banque 2026/1' })))

    expect(reload.mock.calls[0][0]).toMatchObject({ only: ['entry'], data: { ecriture: 10 } })
    const dialog = within(screen.getByRole('dialog', { name: 'Banque 2026/1' }))
    expect(dialog.getByText('Ligne de trésorerie · Triodos')).toBeTruthy()
    fireEvent.click(dialog.getByRole('button', { name: 'Changer le compte de la ligne' }))
    expect(screen.getByRole('dialog', { name: 'Changer le compte' })).toBeTruthy()
  })
})
