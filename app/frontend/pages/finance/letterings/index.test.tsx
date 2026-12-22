import { fireEvent, screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { renderPage } from '../../../test/render_page'
import Index, { type Line, type Props } from './index'

const line = (id: number, signedCents: number): Line => ({
  id,
  dateLabel: `${id} mars 2026`,
  reference: `Achats 2026/${id}`,
  url: `/finance/ecritures/${id}`,
  label: `Pièce ${id}`,
  account: '440000',
  signedCents,
  locked: false,
  hint: null,
})

const props: Props = {
  guide: null,
  entities: [{ label: 'Fondation Les 4 Sources', href: '#', current: true }],
  sides: [{ label: 'Fournisseurs (44)', href: '#', current: true }],
  side: 'suppliers',
  startLabel: '1 janvier 2026',
  summaries: [],
  party: { id: '7', name: 'Gaëlle de Fays', none: false },
  openLines: [line(1, -18000), line(2, 18000), line(3, 5000)],
  openTotal: 3,
  letterings: [],
  thirdPartyOptions: [],
  indexUrl: '/finance/lettrage',
  createUrl: '/finance/lettrage',
  autoUrl: '/finance/lettrage/automatique',
  assignUrl: '/finance/lettrage/attribuer-tiers',
  params: { legalEntityId: 1, side: 'suppliers', thirdPartyId: '7' },
}

describe('Lettrage', () => {
  it('ne lettre que ce qui fait zéro', () => {
    renderPage(Index, props)
    const button = () => screen.getByRole('button', { name: 'Lettrer la sélection' })

    fireEvent.click(screen.getByLabelText('Choisir la ligne du 1 mars 2026'))
    fireEvent.click(screen.getByLabelText('Choisir la ligne du 3 mars 2026'))
    expect(screen.getByText(/il reste 130,00 € au crédit/)).toBeTruthy()
    expect(button()).toHaveProperty('disabled', true)

    fireEvent.click(screen.getByLabelText('Choisir la ligne du 3 mars 2026'))
    fireEvent.click(screen.getByLabelText('Choisir la ligne du 2 mars 2026'))
    expect(screen.getByText('le total fait zéro')).toBeTruthy()
    expect(button()).toHaveProperty('disabled', false)
  })

  it('montre les postes ouverts par tiers sans tiers choisi', () => {
    renderPage(Index, {
      ...props,
      party: null,
      openLines: [],
      openTotal: 0,
      summaries: [{ id: 'none', name: '(sans tiers)', count: 4, dueCents: -5000, none: true, url: '#' }],
    })

    expect(screen.getByText('(sans tiers)')).toBeTruthy()
    expect(screen.getByRole('button', { name: 'Lettrer les paires évidentes' })).toBeTruthy()
  })
})
