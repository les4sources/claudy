import { fireEvent, screen } from '@testing-library/react'
import { router } from '@inertiajs/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import { renderPage } from '../../test/render_page'
import { LiabilityForm, type LiabilityFormProps } from './LiabilityForm'

const props: LiabilityFormProps = {
  liability: {
    label: 'Taxe communale',
    kind: 'dispute',
    legalEntityId: '1',
    thirdPartyId: '',
    teamId: '',
    generalAccountId: '',
    expectedOn: '',
    installments: '1',
    status: 'open',
    notes: '',
    claimed: null,
    low: 600000,
    high: 1200000,
    retained: 1200000,
    paid: null,
  },
  kinds: [{ value: 'dispute', label: 'Litige', hint: 'On conteste.' }],
  statuses: [{ value: 'open', label: 'En cours' }],
  maxInstallments: 60,
  entities: [{ value: '1', label: 'Fondation' }],
  thirdParties: [],
  teams: [],
  accounts: [],
  urls: { index: '/finance/dettes', update: '/finance/dettes/3' },
}

describe('LiabilityForm', () => {
  afterEach(() => vi.restoreAllMocks())

  it('envoie les montants en euros, un montant vidé reste vide (Rails retient alors le haut)', () => {
    const visit = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(LiabilityForm, props)
    fireEvent.change(screen.getByLabelText(/Montant retenu/), { target: { value: '' } })
    fireEvent.change(screen.getByLabelText(/Fourchette, au moins/), { target: { value: '6 500,50' } })
    fireEvent.click(screen.getByRole('button', { name: 'Enregistrer' }))

    expect(visit).toHaveBeenCalledWith(
      '/finance/dettes/3',
      { liability: expect.objectContaining({ claimed: '', low: '6500,50', high: '12000', retained: '', paid: '' }) },
      expect.anything(),
    )
  })

  it('n’envoie rien quand un montant ne se lit pas', () => {
    const visit = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(LiabilityForm, props)
    fireEvent.change(screen.getByLabelText(/Montant réclamé/), { target: { value: 'environ douze' } })
    fireEvent.click(screen.getByRole('button', { name: 'Enregistrer' }))

    expect(visit).not.toHaveBeenCalled()
  })
})
