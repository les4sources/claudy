import { router } from '@inertiajs/react'
import { fireEvent, render, screen } from '@testing-library/react'
import { afterEach, expect, test, vi } from 'vitest'

import { shares } from './batch'
import { BatchCookingForm, type BatchCookingFormProps } from './BatchCookingForm'
import { RecurringChargeForm, type RecurringChargeFormProps } from './RecurringChargeForm'

afterEach(() => vi.restoreAllMocks())

const auto = { selected: true, typed: null }

test('les cuisiniers se partagent les personnes servies, au millième, le reste au premier', () => {
  expect(shares({ 1: auto, 2: auto }, 5)).toEqual({ 1: '2,5', 2: '2,5' })
  expect(shares({ 1: auto, 2: auto, 3: auto }, 10)).toEqual({ 1: '3,334', 2: '3,333', 3: '3,333' })
})

test('une part tapée ne bouge plus, et un cuisinier non coché ne reçoit rien', () => {
  expect(shares({ 1: { selected: true, typed: '4' }, 2: auto, 3: { selected: false, typed: null } }, 6)).toEqual({ 1: '4', 2: '2' })
  expect(shares({ 1: { selected: true, typed: '9' }, 2: auto }, 6)).toEqual({ 1: '9', 2: '' })
})

const batch: BatchCookingFormProps = {
  session: { cookedOn: '2026-12-20', mealsCount: '5', notes: '' },
  accounts: [{ id: 1, name: 'Chevêche', people: '3' }],
  members: [
    { id: 7, name: 'Camille', child: false, household: 'Chevêche', selected: false, portions: '', linkTo: null, createUrl: null, householdUrl: null },
    { id: 8, name: 'Lou', child: true, household: 'Chevêche', selected: false, portions: '', linkTo: null, createUrl: '/humans/new?name=Lou', householdUrl: '/households/1/edit' },
    { id: 9, name: 'Timéo', child: true, household: 'Chevêche', selected: false, portions: '', linkTo: 'Timéo', createUrl: null, householdUrl: null },
  ],
  servingPriceCents: 500,
  cookPriceCents: 350,
  urls: { index: '/batch', update: null },
}

test('la saisie facture les repas, mais paie les personnes', () => {
  const post = vi.spyOn(router, 'post').mockImplementation(() => undefined)
  render(<BatchCookingForm {...batch} />)

  expect(screen.getByText(/75,00/)).toBeTruthy()
  fireEvent.click(screen.getByRole('checkbox', { name: /Camille/ }))
  expect((screen.getByLabelText('Part de Camille') as HTMLInputElement).value).toBe('3')
  expect(screen.getAllByText(/10,50/)).toHaveLength(2)
  expect((screen.getByRole('checkbox', { name: /Lou/ }) as HTMLInputElement).disabled).toBe(true)

  fireEvent.click(screen.getByRole('button', { name: 'Enregistrer la session' }))
  expect(post.mock.calls[0][1]).toMatchObject({ servings: { 1: '3' }, cooks: { 7: { selected: '1', portions: '3' } } })
})

test('un cuisinier enregistré à zéro reste à zéro quand on rouvre la session', () => {
  render(<BatchCookingForm {...batch} members={[{ ...batch.members[0], selected: true, portions: '0' }]} />)

  expect((screen.getByLabelText('Part de Camille') as HTMLInputElement).value).toBe('0')
})

test('un membre qui a déjà sa fiche se coche, et l’écran dit à laquelle il sera relié', () => {
  render(<BatchCookingForm {...batch} />)

  expect(screen.queryByText(/Sera relié/)).toBeNull()
  fireEvent.click(screen.getByRole('checkbox', { name: /Timéo/ }))
  expect(screen.getByText('Sera relié à la fiche « Timéo » de l’équipe')).toBeTruthy()
  expect((screen.getByLabelText('Part de Timéo') as HTMLInputElement).value).toBe('3')
})

test('une charge récurrente n’envoie que ce qui est choisi : un montant ou un tarif, un compte ou un groupe', () => {
  const post = vi.spyOn(router, 'post').mockImplementation(() => undefined)
  const props: RecurringChargeFormProps = {
    charge: {
      label: 'Cagnotte', appliesTo: 'account', memberAccountId: '4', basis: 'flat', flow: '', amountCents: 5000, rateKey: 'cagnotte',
      splitRateKey: '', splitLabel: '', startsOn: '2026-01-01', endsOn: '', active: true,
    },
    scopes: [{ value: 'account', label: 'Un seul compte' }, { value: 'all_households', label: 'Tous les ménages' }],
    bases: [{ value: 'flat', label: 'Forfait' }],
    flows: [],
    accounts: [{ value: '4', label: 'Chevêche' }],
    rates: [{ value: 'cagnotte', label: 'Cagnotte' }],
    urls: { index: '/charges', update: null },
  }
  render(<RecurringChargeForm {...props} />)

  fireEvent.click(screen.getByText('Tous les ménages'))
  fireEvent.click(screen.getByText('Un montant fixe'))
  fireEvent.click(screen.getByRole('button', { name: 'Créer la charge' }))
  expect(post.mock.calls[0][1]).toMatchObject({
    recurring_charge: { applies_to: 'all_households', member_account_id: '', amount_euros: '50', rate_key: '' },
  })
})
