import { fireEvent, screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { renderPage } from '../../../test/render_page'
import Index, { type Account, type Candidate, type OpenItem, type Props } from './index'

const candidate: Candidate = { key: 'line-9', label: 'Bar du Moulin', sub: 'Épicerie 2025', dateLabel: '14 janvier 2026', place: '700001', placeName: 'Épicerie', pending: false, effect: 'down', cents: 20000, url: '/ligne', refusal: null, settleUrl: '/solder?journal_line_id=9' }
const item: OpenItem = { id: 1, label: 'Épicerie à recevoir', dateLabel: '31 décembre 2025', reference: 'Opérations diverses 2025/5', entryId: 3, thirdParty: null, cents: 20000, openCents: 20000, settlements: [], candidates: [candidate], candidateCount: 1, manualUrl: '/od' }
const account: Account = { id: 4, code: '491000', name: 'Produits acquis', settledBy: 'incoming', inactive: false, carriedCents: 20000, openCents: 20000, ledgerUrl: '/livre', openItems: [item], settledItems: [] }
const props: Props = { guide: null, entities: [], years: [], year: { label: '2026', closed: false }, accounts: [account] }

describe('Montants reportés', () => {
  it('propose le mouvement du même montant et dit ce que solder change', () => {
    renderPage(Index, props)

    expect(screen.getByText('Ce que 2025 a laissé en attente, et ce qui le solde en 2026.')).toBeTruthy()
    fireEvent.click(screen.getByRole('button', { name: 'Solder avec ce mouvement' }))
    expect(screen.getByText(/passe du 700001 au 491000, sur place.*Le résultat 2026 baisse de 200,00/)).toBeTruthy()
  })

  it('dit pourquoi un mouvement ne peut pas servir', () => {
    renderPage(Index, { ...props, accounts: [{ ...account, openItems: [{ ...item, candidates: [{ ...candidate, refusal: 'Janvier 2026 est arrêté.' }] }] }] })

    expect(screen.getByText('Janvier 2026 est arrêté.')).toBeTruthy()
    expect(screen.queryByRole('button', { name: 'Solder avec ce mouvement' })).toBeNull()
  })

  it('mène à l’extourne quand rien n’est attendu', () => {
    renderPage(Index, { ...props, accounts: [{ ...account, code: '490000', settledBy: 'reversal', openItems: [{ ...item, candidates: [], candidateCount: 0 }] }] })

    expect(screen.getByRole('link', { name: 'Passer l’extourne' }).getAttribute('href')).toBe('/od')
  })
})
