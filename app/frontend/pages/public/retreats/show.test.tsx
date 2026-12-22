import { fireEvent, render, screen } from '@testing-library/react'
import { beforeEach, expect, it, vi } from 'vitest'

import { testCatalog } from '../../../components/retreats/test_catalog'
import RetreatForm from './show'

const page = vi.hoisted(() => ({ url: '/reservation/mise-au-vert', props: { errors: {} as Record<string, string> } }))
const router = vi.hoisted(() => ({ push: vi.fn(), post: vi.fn() }))
vi.mock('@inertiajs/react', () => ({ router, usePage: () => page }))

beforeEach(() => {
  window.sessionStorage.clear()
  page.url = '/reservation/mise-au-vert'
  page.props.errors = {}
  router.push.mockClear()
  router.post.mockClear()
  vi.stubGlobal('fetch', vi.fn(() => new Promise(() => {})))
})

const show = () => render(<RetreatForm catalog={testCatalog()} referral={null} />)

it('ne passe à la suite qu’avec une date', () => {
  show()
  fireEvent.click(screen.getByRole('button', { name: /Continuer/ }))
  expect(screen.getByRole('alert').textContent).toContain("Choisissez votre jour d'arrivée")
  expect(router.push).not.toHaveBeenCalled()

  fireEvent.click(screen.getByRole('button', { name: 'mercredi 6 janvier 2027' }))
  fireEvent.click(screen.getByRole('button', { name: /Continuer/ }))
  expect(router.push).toHaveBeenCalledWith(expect.objectContaining({ url: '/reservation/mise-au-vert?etape=programme' }))
})

it('revient à la première étape si on ouvre la troisième sans rien avoir choisi', () => {
  page.url = '/reservation/mise-au-vert?etape=coordonnees'
  show()
  expect(screen.getByText('Quelle formule ?')).toBeTruthy()
})

it('rouvre un devis, et en demande un autre à la bonne adresse', () => {
  page.url = '/reservation/mise-au-vert?etape=coordonnees&devis=abc'
  const choices = { arrival: '2027-01-06', people: 9, organization: 'La Pépinière', firstName: 'Camille', email: 'camille@example.com', phone: '+32470123456' }
  render(<RetreatForm catalog={testCatalog()} referral={null} saved={{ token: 'abc', choices }} />)
  expect(screen.getByLabelText<HTMLInputElement>("Nom de l'organisation *").value).toBe('La Pépinière')

  fireEvent.click(screen.getByRole('button', { name: 'Recevoir un devis PDF' }))
  expect(router.post).toHaveBeenCalledWith(
    '/reservation/mise-au-vert/devis', { choices: expect.objectContaining({ people: 9, organization: 'La Pépinière', quote: 'abc' }) }, expect.anything(),
  )
})

it('demande les champs obligatoires, garde la saisie et montre les refus du serveur', () => {
  const { unmount } = show()
  fireEvent.click(screen.getByRole('button', { name: 'mercredi 6 janvier 2027' }))
  unmount()

  page.url = '/reservation/mise-au-vert?etape=coordonnees'
  page.props.errors = { lodging_id: "La Hulotte n'est plus libre à vos dates." }
  show()
  expect(screen.getByRole('alert').textContent).toContain("La Hulotte n'est plus libre")
  fireEvent.click(screen.getByRole('button', { name: /Envoyer/ }))
  expect(screen.getByText('Indiquez votre prénom.')).toBeTruthy()
  expect(screen.getByText('Indiquez un numéro de téléphone.')).toBeTruthy()
  expect(router.post).not.toHaveBeenCalled()
})

it('dit que la tiny house est prise, et ne la laisse pas cocher', () => {
  const catalog = testCatalog()
  catalog.tiny!.busy = ['2027-01-06']
  const choices = { arrival: '2027-01-06', people: 9, facilitator: true, tiny: true }
  page.url = '/reservation/mise-au-vert?etape=programme&devis=abc'
  render(<RetreatForm catalog={catalog} referral={null} saved={{ token: 'abc', choices }} />)
  const tiny = screen.getByRole<HTMLInputElement>('checkbox', { name: /tiny house/ })
  expect(tiny.disabled).toBe(true)
  expect(tiny.checked).toBe(false)
  expect(screen.getByText('Indisponible à vos dates')).toBeTruthy()
  expect(screen.queryByText('Quand ?')).toBeNull()
})
