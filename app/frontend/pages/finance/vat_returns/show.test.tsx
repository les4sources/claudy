import { screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { renderPage } from '../../../test/render_page'
import Show, { type Operation, type Props } from './show'

const operation = (id: number, over: Partial<Operation> = {}): Operation => ({
  id,
  dateLabel: '3 novembre 2026',
  reference: `Ventes 2026/${id}`,
  label: `Pièce ${id}`,
  url: `/finance/ecritures/${id}`,
  thirdParty: 'Client belge',
  baseCents: 100000,
  vatCents: 21000,
  grids: ['03', '54'],
  needs: null,
  late: false,
  out: false,
  nature: 'normal',
  treatment: null,
  choices: [{ value: 'exempt', label: 'Exemptée' }],
  ...over,
})

const props: Props = {
  guide: null,
  entities: [{ label: 'Domaine SRL', href: '#', current: true }],
  years: [],
  tabs: [],
  entityName: 'Domaine SRL',
  settingsUrl: '#',
  quarter: { key: '2026-T4', label: '4e trimestre 2026', url: '#', dueLabel: '25 janvier 2027', over: true, started: true, overdue: false, dueCents: 21000, deductibleCents: 0, balanceCents: 21000, details: { due: '#', deductible: '#', balance: '#' }, pendingCount: 0, filedLabel: null, declaredCents: null, rangeLabel: 'd’octobre à décembre 2026' },
  sections: [{ title: 'TVA due', rows: [{ grid: '54', label: 'TVA sur les ventes', cents: 21000, detail: '#' }] }],
  dueCents: 21000,
  deductibleCents: 0,
  balanceCents: 21000,
  negativeGrids: [],
  operations: [operation(1)],
  withoutDocument: { purchasesCents: 0, salesCents: 0, details: { purchases: '#', sales: '#' } },
  filing: { filed: false, possible: true, today: '2027-01-10' },
  urls: { index: '/finance/tva', treat: '/finance/tva/2026-T4/regime', file: '/finance/tva/2026-T4' },
  legalEntityId: 2,
}

describe('TVA d’un trimestre', () => {
  it('propose le dépôt avec le solde calculé', () => {
    renderPage(Show, props)
    expect(screen.getByText('71')).toBeTruthy()
    expect(screen.getByLabelText('Solde déclaré')).toHaveProperty('value', '210')
    expect(screen.getByRole('button', { name: 'Noter le dépôt' })).toHaveProperty('disabled', false)
  })

  it('retient le dépôt tant qu’une pièce est à préciser', () => {
    renderPage(Show, { ...props, operations: [operation(1), operation(2, { needs: 'Vente sans TVA : dis pourquoi', grids: [] })] })
    expect(screen.getByText('1 pièce à préciser')).toBeTruthy()
    expect(screen.queryByRole('button', { name: 'Noter le dépôt' })).toBeNull()
  })

  it('dit l’écart entre le déposé et le calculé, et la grille 72', () => {
    renderPage(Show, { ...props, balanceCents: -1000, filing: { filed: true, filedLabel: '20 janvier 2027', declaredCents: -2000, reopenable: true } })
    expect(screen.getByText('72')).toBeTruthy()
    expect(screen.getByText(/10,00 € de moins/)).toBeTruthy()
  })
})
