import { fireEvent, render, screen, within } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import { Amount, column, parts } from './Amount'

const answer = (bodies: Record<string, unknown>) =>
  vi.stubGlobal(
    'fetch',
    vi.fn((url: string) => Promise.resolve(new Response(JSON.stringify(bodies[url] ?? { status: 404 }), { status: bodies[url] ? 200 : 404, headers: { 'Content-Type': 'application/json' } }))),
  )

const open = (name: RegExp) => fireEvent.click(screen.getByRole('button', { name }))

afterEach(() => vi.unstubAllGlobals())

describe('Amount', () => {
  it('reste un montant ordinaire sans détail, ou à zéro', () => {
    render(
      <>
        <Amount cents={1200} />
        <Amount cents={0} detail="/finance/detail/ecritures" />
      </>,
    )
    expect(screen.queryByRole('button')).toBeNull()
  })

  it('ouvre les parts connues de la page, sans rien demander, et tait celles à zéro', () => {
    answer({})
    render(<Amount cents={700} detail={parts('Résultat', [['Produits', 1000], ['Charges', 300, null, 'minus'], ['Rien', 0]])} />)
    open(/Voir le détail/)

    const dialog = within(screen.getByRole('dialog'))
    expect(dialog.getByRole('heading', { name: 'Résultat' })).toBeTruthy()
    expect(dialog.getByText('Charges, à retrancher')).toBeTruthy()
    expect(dialog.queryByText('Rien')).toBeNull()
    expect(dialog.queryByText(/d’écart/)).toBeNull()
    expect(fetch).not.toHaveBeenCalled()
  })

  it('descend dans une part retranchée, au montant positif, et revient', async () => {
    answer({ '/charges': { detail: { title: 'Charges', rows: [{ key: '1', label: 'Loyer', cents: 300, entryId: 7 }] } } })
    render(<Amount cents={700} detail={parts('Résultat', [['Produits', 1000], ['Charges', 300, '/charges', 'minus']])} />)
    open(/Voir le détail/)
    open(/Charges, à retrancher/)

    expect(await screen.findByText('Loyer')).toBeTruthy()
    expect(screen.queryByText(/d’écart/)).toBeNull()
    open(/Retour/)
    expect(screen.getByText('Produits')).toBeTruthy()
  })

  it('dit l’écart quand le détail ne fait pas le montant affiché', async () => {
    answer({ '/fige': { detail: { title: 'Théorique', rows: [{ key: '1', label: 'Bar', cents: 900 }] } } })
    render(<Amount cents={1000} detail="/fige" />)
    open(/Voir le détail/)

    expect(await screen.findByText(/1,00 € d’écart/)).toBeTruthy()
  })

  it('dit un détail qui n’existe plus', async () => {
    answer({})
    render(<Amount cents={1000} detail="/parti" />)
    open(/Voir le détail/)

    expect(await screen.findByText(/n’existe plus/)).toBeTruthy()
  })

  it('vise la colonne demandée', () => expect(column('/finance/detail/ecritures?comptes=1', 'solde')).toBe('/finance/detail/ecritures?comptes=1&colonne=solde'))
})
