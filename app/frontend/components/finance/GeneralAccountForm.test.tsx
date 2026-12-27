import { fireEvent, screen } from '@testing-library/react'
import { router } from '@inertiajs/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import { renderPage } from '../../test/render_page'
import { GeneralAccountForm, type GeneralAccountFormProps } from './GeneralAccountForm'

const props: GeneralAccountFormProps = {
  account: { code: '', name: '', klass: '6', nature: 'expense', reconcilable: false, longTerm: false, active: true },
  natures: [
    { value: 'asset', label: 'Actif' },
    { value: 'expense', label: 'Charge' },
    { value: 'revenue', label: 'Produit' },
  ],
  natureByClass: [
    { klass: '5', nature: 'asset' },
    { klass: '6', nature: 'expense' },
    { klass: '7', nature: 'revenue' },
  ],
  urls: { index: '/finance/chart_of_accounts', account: null },
}

const code = () => screen.getByLabelText(/Numéro/)

describe('GeneralAccountForm', () => {
  afterEach(() => vi.restoreAllMocks())

  it('lit la classe et la nature dans le numéro d’un nouveau compte', () => {
    const visit = vi.spyOn(router, 'post').mockImplementation(() => {})
    renderPage(GeneralAccountForm, props)
    fireEvent.change(code(), { target: { value: '700400' } })
    fireEvent.click(screen.getByRole('button', { name: 'Enregistrer' }))

    expect(visit).toHaveBeenCalledWith(props.urls.index, { general_account: expect.objectContaining({ code: '700400', klass: '7', nature: 'revenue' }) }, expect.anything())
  })

  it('garde la nature corrigée à la main quand on finit de taper le numéro', () => {
    renderPage(GeneralAccountForm, props)
    fireEvent.change(code(), { target: { value: '5' } })
    fireEvent.click(screen.getByLabelText('Charge'))
    fireEvent.change(code(), { target: { value: '550' } })

    expect(screen.getByLabelText<HTMLInputElement>('Charge').checked).toBe(true)
  })

  it('ne reclasse jamais un compte existant', () => {
    renderPage(GeneralAccountForm, { ...props, account: { ...props.account, code: '613000' }, urls: { ...props.urls, account: '/finance/chart_of_accounts/3' } })
    fireEvent.change(code(), { target: { value: '713000' } })

    expect(screen.getByLabelText<HTMLInputElement>('Charge').checked).toBe(true)
  })
})
