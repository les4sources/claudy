import { router } from '@inertiajs/react'
import { act, fireEvent, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import type { QueueLine } from '../../../components/finance/queue/types'
import { renderPage } from '../../../test/render_page'
import Unallocated, { type Props } from './unallocated'

const line = (id: number, title: string, more: Partial<QueueLine> = {}): QueueLine => ({
  id,
  date: '2026-12-24',
  longDate: '24 décembre 2026',
  title,
  party: 'Luminus',
  source: { kind: 'bank', triodos: false, title: 'Triodos (Banque)' },
  amountCents: -18450,
  remainingCents: -18450,
  started: false,
  status: { kind: 'todo', label: 'À affecter' },
  comments: null,
  url: `/finance/cash_entries/${id}`,
  detail: {
    heading: 'Luminus',
    account: 'Triodos',
    counterparty: 'Luminus',
    iban: null,
    valueDate: '24 décembre 2026',
    transactionCode: null,
    statementRef: null,
    communication: title,
    label: null,
    allocations: [],
  },
  hint: null,
  leads: [],
  suggestion: {
    id: 90 + id,
    account: '612000 Énergie',
    team: null,
    amountCents: -18450,
    rationale: 'Règle « Énergie »',
    source: 'Règle',
    confidence: 90,
    consignorId: null,
    url: `/finance/allocation_suggestions/${90 + id}`,
  },
  suggestionUrl: null,
  staysUrl: null,
  form: { entityId: '1', craft: false, consignorId: '', allocateUrl: `/finance/cash_entries/${id}/allocations` },
  ...more,
})

const props: Props = {
  guide: null,
  counts: { pending: 2, filtered: 2 },
  filter: { q: '', cashAccountId: '', sens: '', from: '', to: '', min: '', max: '', accounts: [], directions: [], chips: [] },
  page: { number: 1, count: 1, total: 2, perPage: 50, baseUrl: '/finance/cash_entries/unallocated?page=' },
  list: {
    key: 'a',
    days: [
      { date: '2026-12-24', day: 24, month: 'décembre', weekday: 'jeudi', year: null, title: 'jeudi 24 décembre 2026', lines: [line(1, 'Facture de novembre'), line(2, 'Facture de décembre')] },
    ],
    choices: { accounts: [], teams: [], entities: [{ value: '1', label: 'Fondation' }], events: [], consignors: [], craftAccountId: null },
    flows: [],
  },
  touched: null,
  urls: { queue: '/finance/cash_entries/unallocated', rules: '#', journal: '#', propose: '#' },
}

// Rails répond à un geste par la seule ligne touchée.
const answer = (touched: Props['touched']) =>
  vi.spyOn(router, 'visit').mockImplementation((_url, options) => {
    void options?.onSuccess?.({ props: { ...props, touched } } as never)
    options?.onFinish?.({} as never)
  })

const accept = () => {
  fireEvent.click(screen.getAllByRole('button', { name: 'Affecter' })[0])
  act(() => fireEvent.click(screen.getByRole('button', { name: 'Accepter' })))
}

describe('À affecter', () => {
  afterEach(() => vi.restoreAllMocks())

  it('retire la ligne affectée et laisse les autres en place', () => {
    const visit = answer({ id: 1, error: null, line: null })
    renderPage(Unallocated, props)
    accept()

    expect(visit.mock.calls[0][1]).toMatchObject({ method: 'patch', data: { decision: 'accept' }, only: ['touched', 'counts'] })
    expect(screen.queryByText('Facture de novembre')).toBeNull()
    expect(screen.getByText('Facture de décembre')).toBeTruthy()
  })

  it('écrit le refus dans la ligne, qui reste ouverte', () => {
    answer({ id: 1, error: 'Aucun exercice ouvert', line: line(1, 'Facture de novembre') })
    renderPage(Unallocated, props)
    accept()

    expect(screen.getByText('Aucun exercice ouvert')).toBeTruthy()
    expect(screen.getByRole('button', { name: 'Accepter' })).toBeTruthy()
  })

  it('montre le détail de la ligne sans quitter la file', () => {
    renderPage(Unallocated, props)
    fireEvent.click(screen.getByRole('button', { name: 'Facture de novembre' }))

    expect(screen.getByRole('link', { name: 'Ouvrir la page de la ligne' }).getAttribute('href')).toBe('/finance/cash_entries/1')
  })

  it('dit quand rien n’attend', () => {
    renderPage(Unallocated, { ...props, counts: { pending: 0, filtered: 0 }, list: { ...props.list, days: [] } })

    expect(screen.getByText('Rien à affecter')).toBeTruthy()
  })
})
