import { describe, expect, it } from 'vitest'

import { EMPTY_DRAFT, EMPTY_LINE, budgetPayload, isTouched, lineErrors, totalDetail, totalsOf, typed, type BudgetRow } from './budget'
import { toCents } from '../../utils/money'

const loyer: BudgetRow = { key: '0-1', code: '613000', name: 'Loyers', expense: true, referenceCents: 240_000, budgetCents: 240_000, detail: '/loyer' }
const repas: BudgetRow = { key: '4-2', code: '700100', name: 'Repas', expense: false, referenceCents: 500_050, budgetCents: null, detail: '/repas' }

describe('le budget détaillé', () => {
  it('suit la saisie : une case corrigée change les totaux', () => {
    const draft = { ...EMPTY_DRAFT, amounts: { '0-1': '2 600', '4-2': '5 000' } }
    expect(totalsOf([loyer, repas], (row) => toCents(typed(row, draft)))).toEqual({ revenue: 500_000, expense: 260_000, net: 240_000 })
  })

  it('ouvre un résultat pôle par pôle, charges retranchées', () => {
    const detail = totalDetail('Résultat réel', [{ name: 'Accueil', rows: [loyer] }, { name: 'Cuisine', rows: [repas] }], 'net', (row) => row.referenceCents, true)
    expect(detail.rows.map((row) => [row.label, row.cents])).toEqual([
      ['Accueil', -240_000],
      ['Cuisine', 500_050],
    ])
    const [accueil] = detail.rows
    expect(accueil.detail).toMatchObject({ rows: [{ label: '613000 Loyers, à retrancher', cents: -240_000, detail: '/loyer', minus: true }] })
  })

  it('envoie toute la feuille, une case vidée en blanc pour retirer sa ligne', () => {
    expect(budgetPayload([loyer, repas], { ...EMPTY_DRAFT, amounts: { '0-1': '' } })).toEqual({ amounts: { '0-1': '', '4-2': '' } })
    expect(budgetPayload([loyer], { amounts: { '0-1': '1.200,50' }, line: { teamId: '4', accountId: '2', amount: '5 000' } })).toEqual({
      amounts: { '0-1': '1200,50' },
      new_line: { team_id: '4', general_account_id: '2', amount: '5000' },
    })
  })

  it('n’envoie rien si une case est illisible', () => {
    expect(budgetPayload([loyer], { ...EMPTY_DRAFT, amounts: { '0-1': 'mille' } })).toBeNull()
    expect(budgetPayload([loyer], { amounts: {}, line: { ...EMPTY_LINE, accountId: '2', amount: 'mille' } })).toBeNull()
  })

  it('refuse une ligne ajoutée à moitié', () => {
    expect(lineErrors(EMPTY_LINE)).toEqual({})
    expect(lineErrors({ ...EMPTY_LINE, amount: '12' }).account).toBeDefined()
    expect(lineErrors({ ...EMPTY_LINE, accountId: '2' }).amount).toBeDefined()
    expect(isTouched(EMPTY_DRAFT)).toBe(false)
    expect(isTouched({ ...EMPTY_DRAFT, amounts: { '0-1': '' } })).toBe(true)
  })
})
