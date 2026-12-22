import { fireEvent, screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { renderPage } from '../../../test/render_page'
import New, { type Props } from './new'

const props: Props = {
  guide: { purpose: 'Les opérations diverses.', steps: ['Une ligne par compte.'], terms: [{ word: 'Extourne', definition: 'L’inverse.' }] },
  options: {
    entities: [{ value: '1', label: 'Fondation Les 4 Sources' }],
    accounts: [
      { value: '10', label: '491000 Produits acquis' },
      { value: '11', label: '700000 Locations' },
    ],
    thirdParties: [],
    teams: [],
  },
  closedMonths: ['2026-01'],
  defaults: {
    legalEntityId: '1',
    entryDate: '2026-01-01',
    label: 'Extourne des régularisations',
    reason: '',
    lines: [
      { accountId: '10', debitCents: null, creditCents: 85000, thirdPartyId: '', teamId: '', label: '' },
      { accountId: '', debitCents: null, creditCents: null, thirdPartyId: '', teamId: '', label: '' },
    ],
  },
  prefilled: true,
  regularisationsUrl: null,
  createUrl: '/finance/operations-diverses',
  indexUrl: '/finance/operations-diverses',
}

describe('Nouvelle opération diverse', () => {
  it('dit l’écart tant que l’opération ne tombe pas juste, et bloque l’envoi', () => {
    renderPage(New, props)

    expect(screen.getByText(/Écart de 850,00/)).toBeTruthy()
    expect(screen.getByRole('button', { name: 'Vérifier et passer' })).toHaveProperty('disabled', true)
    expect(screen.getByText('Régularisations de l’à-nouveau, en miroir')).toBeTruthy()
    expect(screen.getByText(/Ce mois est déjà arrêté/)).toBeTruthy()
  })

  it('montre l’aperçu avant de passer quand les colonnes sont égales', () => {
    renderPage(New, props)

    const debits = screen.getAllByLabelText('Débit')
    fireEvent.change(debits[1], { target: { value: '850' } })

    expect(screen.getByText('Équilibrée')).toBeTruthy()
    fireEvent.click(screen.getByRole('button', { name: 'Vérifier et passer' }))
    expect(screen.getByText('Passer cette opération au grand livre ?')).toBeTruthy()
  })
})
