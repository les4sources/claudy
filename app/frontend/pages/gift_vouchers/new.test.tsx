import { router } from '@inertiajs/react'
import { fireEvent, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import { renderPage } from '../../test/render_page'
import New from './new'

const props = { minEuros: 20, maxEuros: 2000, urls: { submit: '/gift_vouchers', index: '/gift_vouchers' } }
const fill = (label: string, value: string) => fireEvent.change(screen.getByLabelText(label), { target: { value } })
const submit = () => fireEvent.click(screen.getByRole('button', { name: 'Créer le bon' }))

afterEach(() => vi.restoreAllMocks())

describe('Bon vendu à l’accueil', () => {
  it('refuse un montant hors bornes avant d’envoyer', () => {
    const post = vi.spyOn(router, 'post').mockImplementation(() => {})
    renderPage(New, props)
    fill('Montant', '5')
    submit()
    expect(post).not.toHaveBeenCalled()
    expect(screen.getAllByText(/Écris un montant entre 20 et 2000 €/).length).toBeGreaterThan(0)
  })

  it('un virement n’est pas encore encaissé, le liquide si', () => {
    const post = vi.spyOn(router, 'post').mockImplementation(() => {})
    renderPage(New, props)
    fill('Montant', '65,50')
    fill('Acheté par', 'Iris')
    fill('Son email', 'iris@example.org')
    fireEvent.click(screen.getByLabelText('Virement'))
    submit()
    expect(post.mock.calls[0][1]).toMatchObject({ gift_voucher: { amount_euros: '65.50', payment_method: 'bank_transfer', paid_now: '0' } })
  })
})
