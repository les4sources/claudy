import { fireEvent, render, screen } from '@testing-library/react'
import { beforeEach, expect, it, vi } from 'vitest'

import { testCatalog } from '../../../components/workshops/test_catalog'
import WorkshopForm from './show'

const page = vi.hoisted(() => ({ url: '/reservation/stage', props: { errors: {} as Record<string, string> } }))
const router = vi.hoisted(() => ({ push: vi.fn(), post: vi.fn() }))
vi.mock('@inertiajs/react', () => ({ router, usePage: () => page }))

const VOUS = /\b(vous|votre|vos)\b|(Indiqu|Choisiss|Vérifi|Touch)ez/i

beforeEach(() => {
  window.sessionStorage.clear()
  page.url = '/reservation/stage'
  page.props.errors = {}
  router.push.mockClear()
  router.post.mockClear()
  vi.stubGlobal('fetch', vi.fn(() => new Promise(() => {})))
})

const saved = (choices = {}) => ({
  token: 'abc',
  choices: { type: 'Autre', arrival: '2027-01-08', people: 12, sleepers: 12, firstName: 'Camille', email: 'camille@example.com', phone: '+32470123456', ...choices },
})

it('demande le type de stage et une date avant de continuer', () => {
  const { container } = render(<WorkshopForm catalog={testCatalog()} referral={null} />)
  fireEvent.click(screen.getByRole('button', { name: /Continuer/ }))
  expect(screen.getAllByRole('alert').map((alert) => alert.textContent)).toEqual(['Choisis le type de stage.', "Choisis ton jour d'arrivée dans le calendrier."])
  expect(router.push).not.toHaveBeenCalled()

  fireEvent.click(screen.getByRole('button', { name: 'Yoga ou méditation' }))
  fireEvent.click(screen.getByRole('button', { name: 'vendredi 8 janvier 2027' }))
  fireEvent.click(screen.getByRole('button', { name: /Continuer/ }))
  expect(router.push).toHaveBeenCalledWith(expect.objectContaining({ url: '/reservation/stage?etape=lieu' }))
  // « Combien serez-vous ? » s'adresse au groupe.
  expect(container.textContent?.replace('Combien serez-vous ?', '')).not.toMatch(VOUS)
})

it('propose La totale quand elle coûte moins, et la retient', async () => {
  page.url = '/reservation/stage?etape=lieu&devis=abc'
  const estimate = { lines: [], totalCents: 300000, perPersonCents: 25000, depositCents: 150000, cautionCents: 0, fullPackage: { totalCents: 244000, savingCents: 56000 } }
  vi.stubGlobal('fetch', vi.fn(() => Promise.resolve({ ok: true, json: () => Promise.resolve(estimate) })))
  const { container } = render(<WorkshopForm catalog={testCatalog()} referral={null} saved={saved({ lodgingId: 3, hall: 'grande_salle' })} />)
  expect(container.textContent).not.toMatch(VOUS)
  fireEvent.click(await screen.findByRole('button', { name: 'Passer à La totale' }))
  expect(screen.getByText('Comprise dans La totale')).toBeTruthy()
})

it('envoie la demande et le devis à la bonne adresse, au tutoiement', () => {
  page.url = '/reservation/stage?etape=coordonnees&devis=abc'
  const { container } = render(<WorkshopForm catalog={testCatalog()} referral={null} saved={saved()} />)
  expect(container.textContent).not.toMatch(VOUS)
  fireEvent.click(screen.getByRole('button', { name: /Envoyer/ }))
  fireEvent.change(screen.getByLabelText('Prénom *'), { target: { value: '' } })
  expect(router.post).toHaveBeenCalledWith('/reservation/stage', { choices: expect.objectContaining({ type: 'Autre', people: 12, quote: 'abc' }) }, expect.anything())
})

it('dit ce qui manque', () => {
  page.url = '/reservation/stage?etape=coordonnees&devis=abc'
  render(<WorkshopForm catalog={testCatalog()} referral={null} saved={saved({ firstName: '', phone: '' })} />)
  fireEvent.click(screen.getByRole('button', { name: 'Recevoir un devis PDF' }))
  expect(screen.getByText('Indique ton prénom.')).toBeTruthy()
  expect(screen.getByText('Indique un numéro de téléphone.')).toBeTruthy()
  expect(router.post).not.toHaveBeenCalled()
})
