import { router } from '@inertiajs/react'
import { fireEvent, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import { renderPage } from '../../test/render_page'
import { ConsignorForm, type ConsignorFormProps } from './ConsignorForm'
import { LodgingForm } from './LodgingForm'
import { Notebook, type NotebookProps } from './Notebook'
import { RoleMatrix } from './RoleMatrix'

const fill = (label: string | RegExp, value: string) => fireEvent.change(screen.getByLabelText(label), { target: { value } })
const press = (name: string) => fireEvent.click(screen.getByRole('button', { name }))
const patch = () => vi.spyOn(router, 'patch').mockImplementation(() => {})

afterEach(() => vi.restoreAllMocks())

describe('RoleMatrix', () => {
  const props = {
    label: 'Les rôles',
    corner: 'Compte',
    rows: [
      { id: 1, name: 'Ana', roles: ['sourcier'] },
      { id: 2, name: 'Bob', roles: ['kid'] },
    ],
    roles: [
      { value: 'sourcier', label: 'Sourcier' },
      { value: 'kid', label: 'Kid' },
    ],
    describe: (row: { name: string }) => row.name,
    cellLabel: (row: { name: string }, role: { label: string }) => `${role.label} pour ${row.name}`,
    param: 'users',
    url: '/access_roles',
    submitLabel: 'Enregistrer',
  }

  it('n’envoie que les lignes modifiées', () => {
    const visit = patch()
    renderPage(RoleMatrix, props)
    fireEvent.click(screen.getByLabelText('Kid pour Ana'))
    press('Enregistrer')

    expect(visit).toHaveBeenCalledWith('/access_roles', { users: { 1: ['sourcier', 'kid'] } }, expect.anything())
  })

  it('oublie une ligne remise comme avant', () => {
    renderPage(RoleMatrix, props)
    fireEvent.click(screen.getByLabelText('Kid pour Ana'))
    fireEvent.click(screen.getByLabelText('Kid pour Ana'))

    expect(screen.getByRole<HTMLButtonElement>('button', { name: 'Enregistrer' }).disabled).toBe(true)
  })

  it('peut retirer le dernier rôle d’un compte', () => {
    const visit = patch()
    renderPage(RoleMatrix, props)
    fireEvent.click(screen.getByLabelText('Kid pour Bob'))
    press('Enregistrer')

    expect(visit).toHaveBeenCalledWith('/access_roles', { users: { 2: [''] } }, expect.anything())
  })
})

describe('ConsignorForm', () => {
  const props: ConsignorFormProps = {
    consignor: { name: '', email: '', humanId: '', portalEnabled: false, commissionPercent: '20', settlementMode: 'invoice', iban: '', startsOn: '', endsOn: '', active: true, notes: '' },
    humans: [{ value: '4', label: 'Ana Test', email: 'ana@example.com' }],
    modes: [
      { value: 'invoice', label: 'L’artisan facture' },
      { value: 'transfer', label: 'Virement' },
    ],
    persisted: false,
    urls: { index: '/consignors', submit: '/consignors' },
  }

  it('ne demande l’IBAN que si on lui verse son net', () => {
    renderPage(ConsignorForm, props)
    expect(screen.queryByLabelText('IBAN')).toBeNull()
    fireEvent.click(screen.getByLabelText('Virement'))
    expect(screen.getByLabelText('IBAN')).toBeTruthy()
  })
})

describe('Notebook', () => {
  const check: NotebookProps = {
    channel: 'bread',
    label: 'Boulangerie',
    keyword: 'PAIN',
    account: '701003 Boulangerie',
    state: 'todo',
    period: 'juin 2026',
    sheetsTotalCents: 0,
    transferTotalCents: 0,
    cashTotalCents: 0,
    sheetNumbers: '',
    notes: '',
    receivedCents: 4200,
    gapCents: null,
    unmarkedCents: 0,
    transferGapCents: 0,
    validated: null,
    url: '/shop/monthly_checks/2026-06/bread',
  }

  it('enregistre un brouillon, et ne fige l’écart qu’après confirmation', () => {
    const visit = patch()
    renderPage(Notebook, { check, settingsUrl: '/shop/settings' })
    fill('Total des feuilles', '80,50')
    press('Enregistrer')
    expect(visit).toHaveBeenLastCalledWith(check.url, { shop_monthly_check: expect.objectContaining({ sheets_total: '80,50' }) }, expect.anything())

    press('Valider et figer l’écart')
    expect(visit).toHaveBeenCalledTimes(1)
    press('Valider')
    expect(visit).toHaveBeenLastCalledWith(check.url, expect.objectContaining({ validate: '1' }), expect.anything())
  })
})

describe('LodgingForm', () => {
  it('envoie le lien et nomme le champ refusé par Rails', () => {
    const visit = patch().mockImplementation((_url, _data, options: any) => options.onError({ airbnbIcalUrl: 'Colle le lien d’Airbnb.' }))
    renderPage(LodgingForm, { name: 'La Hulotte', lodging: { airbnbIcalUrl: '' }, persisted: true, urls: { index: '/lodgings', submit: '/lodgings/1' } })
    fill(/Lien du calendrier/, 'https://example.com')
    press('Enregistrer')

    expect(visit).toHaveBeenCalledWith('/lodgings/1', { lodging: { airbnb_ical_url: 'https://example.com' } }, expect.anything())
    expect(screen.queryByText('airbnbIcalUrl')).toBeNull()
    expect(screen.getByLabelText(/Lien du calendrier/).getAttribute('aria-invalid')).toBe('true')
  })
})
