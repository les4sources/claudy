import { fireEvent, render, screen, waitFor, within } from '@testing-library/react'
import { afterEach, beforeEach, expect, it, vi } from 'vitest'

import Show, { type Props } from './show'

const { get, reload, visit } = vi.hoisted(() => ({ get: vi.fn(), reload: vi.fn(), visit: vi.fn() }))

vi.mock('@inertiajs/react', async (original) => ({ ...(await original<object>()), Head: () => null, router: { get, reload, visit, on: () => () => {} } }))

const stay = (id: number, dates: string) => ({
  id, url: `/stays/${id}`, dates, contact: 'Iris Exemple', platform: null, category: null, composition: ['Hébergement'], totalCents: 48_500,
  status: { kind: 'ok' as const, label: 'Confirmé' }, payment: null,
})

const props = (over: Partial<Props> = {}): Props => ({
  customer: { id: 1, name: 'Iris Exemple', email: 'iris@example.org', type: 'Particulier', catchAll: false, phone: null, organizationName: null, vatNumber: null, language: 'Français', internal: false, notesHtml: null },
  upcoming: [stay(11, '9 → 10 janvier 2027'), stay(12, '16 → 17 janvier 2027')],
  past: [stay(13, '3 → 5 octobre 2026')],
  emails: [{ id: 5, subject: 'Ta réservation', sentOn: '1 octobre 2026, 9h30', issue: null }],
  email: null,
  deletionBlocker: '3 séjours',
  urls: { index: '/customers', show: '/customers/1', edit: '/customers/1/edit', merge: '/customers/1/merge', reassign: '/customers/1/reassign', stayMerge: { setup: '/setup', preview: '/preview', commit: '/merge' } },
  ...over,
})

const pick = (dates: string) => fireEvent.click(screen.getByRole('checkbox', { name: `Choisir le séjour du ${dates}` }))
const bar = () => screen.getByRole('region', { name: 'Sélection' })
const answer = (body: object, status = 200) => ({ ok: status < 400, status, headers: new Headers({ 'content-type': 'application/json' }), json: async () => body, text: async () => JSON.stringify(body) })

const fetched = vi.fn()
beforeEach(() => vi.stubGlobal('fetch', fetched))
afterEach(() => {
  vi.unstubAllGlobals()
  vi.resetAllMocks()
})

it('fusionne les séjours cochés : lequel garder, aperçu, puis retour sur la fiche', async () => {
  const candidate = (id: number, name: string) => ({ id, name, email: null, dates: '9 → 10 janvier 2027', status: { kind: 'ok', label: 'Confirmé' }, origin: 'Encodé à la main le 1 octobre 2026', composition: 'La Hulotte', notes: [], totalCents: 48_500, payments: 'rien d’encaissé' })
  fetched
    .mockResolvedValueOnce(answer({ stays: [candidate(11, 'Iris'), candidate(13, 'Iris bis')], suggestedId: 11, suggestedReason: 'le plus ancien', differentCustomers: false }))
    .mockResolvedValueOnce(answer({ target: { id: 13, name: 'Iris bis', dates: null }, groups: [], totalCents: 97_000, paidCents: 0, balanceCents: 97_000, sources: [{ id: 11, name: 'Iris' }], warnings: [], error: null }))
    .mockResolvedValueOnce(answer({ redirect: '/customers/1' }))
  render(<Show {...props()} />)
  expect(screen.queryByRole('region', { name: 'Sélection' })).toBeNull()

  pick('9 → 10 janvier 2027')
  expect(within(bar()).getByRole<HTMLButtonElement>('button', { name: 'Choisis au moins 2 séjours' }).disabled).toBe(true)
  pick('3 → 5 octobre 2026')
  fireEvent.click(within(bar()).getByRole('button', { name: 'Fusionner 2 séjours' }))

  expect((await screen.findByRole<HTMLInputElement>('radio', { name: /#11/ })).checked).toBe(true)
  fireEvent.click(screen.getByRole('radio', { name: /#13/ }))
  fireEvent.click(screen.getByRole('button', { name: 'Voir l’aperçu' }))
  expect(await screen.findByText('#11 (Iris)')).toBeTruthy()
  fireEvent.click(screen.getByRole('button', { name: 'Fusionner' }))

  await waitFor(() => expect(visit).toHaveBeenCalledWith('/customers/1'))
  const [url, options] = fetched.mock.calls[2]
  expect(url).toBe('/merge')
  expect(JSON.parse(options.body)).toEqual({ stay_ids: [11, 13], target_id: 13, return_url: '/customers/1' })
  expect(screen.queryByRole('region', { name: 'Sélection' })).toBeNull()
})

it('garde la fenêtre et dit pourquoi quand la fusion est refusée', async () => {
  fetched.mockResolvedValueOnce(answer({ error: 'Choisis au moins deux séjours à fusionner.' }, 422))
  render(<Show {...props()} />)
  pick('9 → 10 janvier 2027')
  pick('16 → 17 janvier 2027')
  fireEvent.click(within(bar()).getByRole('button', { name: 'Fusionner 2 séjours' }))

  expect(await screen.findByText('Choisis au moins deux séjours à fusionner.')).toBeTruthy()
  expect(visit).not.toHaveBeenCalled()
})

it('ne charge les autres clients qu’en ouvrant « Assigner », et réclame un choix', () => {
  render(<Show {...props({ targets: undefined })} />)
  pick('9 → 10 janvier 2027')
  expect(reload).not.toHaveBeenCalled()
  fireEvent.click(within(bar()).getByRole('button', { name: 'Assigner à un autre client' }))
  expect(reload).toHaveBeenCalledWith({ only: ['targets'] })

  const dialog = screen.getByRole('dialog', { name: 'Assigner ce séjour à un autre client' })
  fireEvent.click(within(dialog).getByRole('radio', { name: 'Un nouveau client' }))
  fireEvent.click(within(dialog).getByRole('button', { name: 'Assigner' }))
  expect(within(dialog).getByText('Écris au moins un nom ou un email.')).toBeTruthy()
})

it('isole le contenu d’un email, et dit quand il n’a pas été conservé', () => {
  const email = { id: 5, subject: 'Ta réservation', to: 'iris@example.org', sentAt: 'jeudi 1 octobre 2026 à 9h30', issue: null, issueAt: null, issueDetail: null, tag: null, html: '<p>Bonjour</p>', text: null }
  const { rerender } = render(<Show {...props({ email })} />)
  expect(screen.getByTitle('Contenu de l’email').getAttribute('sandbox')).toBe('')

  rerender(<Show {...props({ email: { ...email, html: null } })} />)
  expect(screen.getByText('Le contenu de cet email n’a pas été conservé.')).toBeTruthy()
})
