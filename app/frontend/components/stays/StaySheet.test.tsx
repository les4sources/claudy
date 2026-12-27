import { act, fireEvent, render, screen, waitFor, within } from '@testing-library/react'
import { afterEach, beforeEach, expect, it, vi } from 'vitest'

import { sheetOf } from './fixtures'
import { StayPanel } from './StayPanel'
import { StaySheet } from './StaySheet'
import type { Payment, Sheet } from './types'

const request = vi.fn()

const answer = (body: object, status = 200) =>
  Promise.resolve(new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } }))
const sent = (call = 0) => {
  const [url, options] = request.mock.calls[call]
  return { url, method: options.method, data: options.body && JSON.parse(options.body) }
}

beforeEach(() => vi.stubGlobal('fetch', request))
afterEach(() => {
  request.mockReset()
  vi.unstubAllGlobals()
})

const PAYMENT: Payment = {
  id: 'p1', method: 'Virement', status: { kind: 'wait', label: 'En attente' }, pending: true, refunded: false, date: '1 août 2026', dateTitle: null, amount: '50,00 €',
  edit: { url: '/payments/p1', amountCents: 5000, paidOn: null, method: 'bank_transfer', methods: [{ value: 'bank_transfer', label: 'Virement' }], deletable: true }, source: null,
}
const withPayment = (): Sheet => ({ ...sheetOf(), money: { ...sheetOf().money, payments: [PAYMENT] } })

it('demande avant de confirmer, puis montre la fiche à jour et le message', async () => {
  request.mockReturnValue(answer({ sheet: sheetOf({ step: 2, actions: { ...sheetOf().actions, status: 'confirmed', hint: 'Email envoyé.' } }), notice: 'Statut mis à jour.', alert: null }))
  render(<StaySheet initial={sheetOf()} />)

  fireEvent.click(screen.getByRole('button', { name: 'Confirmer le séjour' }))
  expect(request).not.toHaveBeenCalled()
  const ask = screen.getByRole('dialog', { name: 'Confirmer ce séjour ?' })
  fireEvent.click(within(ask).getByRole('button', { name: 'Confirmer le séjour' }))

  await screen.findByText('Statut mis à jour.')
  expect(sent()).toEqual({ url: '/stays/12/update_status', method: 'PATCH', data: { status: 'confirmed' } })
  expect(screen.getByRole('link', { name: 'Modifier le séjour' }).getAttribute('href')).toBe('/stays/12/edit')
  expect(screen.queryByRole('button', { name: 'Confirmer le séjour' })).toBeNull()
})

it('sur un séjour passé, demande s’il faut écrire au client', async () => {
  request.mockReturnValue(answer({ sheet: null, notice: 'ok', alert: null }))
  render(<StaySheet initial={sheetOf({ actions: { ...sheetOf().actions, past: { ended: '5 août 2026', email: 'famille@example.com', sent: null } } })} />)

  fireEvent.click(screen.getByRole('button', { name: 'Confirmer le séjour' }))
  fireEvent.click(screen.getByRole('button', { name: 'Confirmer sans email' }))
  await waitFor(() => expect(sent().data).toEqual({ status: 'confirmed', notify_customer: '0' }))
})

it('ne propose que ce que le statut permet', () => {
  const { rerender } = render(<StaySheet initial={sheetOf()} />)
  fireEvent.click(screen.getByRole('button', { name: 'Autres actions' }))
  expect(screen.getAllByRole('menuitem').map((item) => item.textContent)).toEqual([
    'Modifier le séjour', 'Pré-confirmer et demander l’acompte', 'Refuser la demande…', 'Annuler le séjour',
  ])

  rerender(<StaySheet initial={sheetOf({ canceled: true, actions: { ...sheetOf().actions, status: 'canceled', preConfirmUrl: null, refuseUrl: null } })} />)
  expect(screen.getByRole('button', { name: 'Réactiver le séjour' })).toBeTruthy()
  expect(screen.queryByText('Annuler le séjour')).toBeNull()
})

it('un refus garde ce qui a été tapé, et le dit', async () => {
  request.mockReturnValue(answer({ sheet: sheetOf(), notice: null, alert: 'Montant illisible' }, 422))
  render(<StaySheet initial={sheetOf()} />)

  const amount = screen.getByLabelText(/^Montant/) as HTMLInputElement
  fireEvent.change(amount, { target: { value: '12,50' } })
  fireEvent.click(screen.getByRole('button', { name: 'Ajouter le paiement' }))

  await screen.findByText('Montant illisible')
  expect(sent().data).toEqual({ payment: { amount: '12.5', paid_on: '', payment_method: 'bank_transfer', status: 'paid' } })
  expect(amount.value).toBe('12,50')
})

it('une connexion coupée se dit, sans rien perdre', async () => {
  request.mockRejectedValue(new TypeError('Failed to fetch'))
  render(<StaySheet initial={withPayment()} />)
  fireEvent.click(screen.getByRole('button', { name: 'Marquer payé' }))
  await screen.findByText(/La connexion a coupé/)
  expect(sent()).toEqual({ url: '/payments/p1', method: 'PATCH', data: { payment: { status: 'paid' } } })
})

it('un seul geste à la fois : un double clic n’envoie qu’une fois', async () => {
  let resolve: (value: Response) => void = () => undefined
  request.mockReturnValue(new Promise((done) => (resolve = done)))
  render(<StaySheet initial={withPayment()} />)
  const button = screen.getByRole('button', { name: 'Marquer payé' })
  fireEvent.click(button)
  fireEvent.click(button)
  expect(request).toHaveBeenCalledTimes(1)
  await act(async () => resolve(await answer({ sheet: sheetOf(), notice: 'Fait.', alert: null })))
})

it('du panneau, le lien « Modifier » ramène à la page d’où l’on vient, fiche rouverte', () => {
  window.history.replaceState(null, '', '/stays?status=all')
  render(<StaySheet initial={sheetOf({ actions: { ...sheetOf().actions, status: 'confirmed' } })} onClose={vi.fn()} />)
  expect(screen.getByRole('link', { name: 'Modifier le séjour' }).getAttribute('href')).toBe(
    `/stays/12/edit?return_to=${encodeURIComponent('/stays?status=all&open_stay=12')}`,
  )
  window.history.replaceState(null, '', '/')
})

it('le panneau charge la fiche, et propose de réessayer quand elle ne vient pas', async () => {
  request.mockRejectedValueOnce(new TypeError('Failed to fetch')).mockReturnValueOnce(answer({ sheet: sheetOf(), notice: null, alert: null }))
  const close = vi.fn()
  render(<StayPanel url="/stays/12" onClose={close} />)
  fireEvent.click(await screen.findByRole('button', { name: 'Réessayer' }))
  await screen.findByRole('heading', { name: 'Famille Exemple' })
  fireEvent.click(screen.getByRole('button', { name: 'Fermer' }))
  expect(close).toHaveBeenCalled()
})

it('cherche les Pizza Parties seulement quand on le demande', async () => {
  request.mockReturnValue(answer({ error: null, candidates: [{ externalId: 7, title: 'Samedi 1 août · Scouts', customer: null, paid: false, amount: '90 €', attached: null }] }))
  render(<StaySheet initial={sheetOf()} />)
  expect(request).not.toHaveBeenCalled()
  fireEvent.click(screen.getByRole('button', { name: 'Rattacher une Pizza Party' }))
  await screen.findByText('Samedi 1 août · Scouts')
  expect(sent()).toMatchObject({ url: '/parties', method: 'GET' })
  expect(screen.getByText('Pas encore payée')).toBeTruthy()
})

it('pose le logo de la plateforme à gauche du nom', () => {
  render(<StaySheet initial={{ ...sheetOf(), platform: 'airbnb' }} />)
  const logo = screen.getByRole('img', { name: 'Airbnb' })
  expect(logo.nextSibling?.textContent).toBe(sheetOf().title)
})
