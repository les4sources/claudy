import { router } from '@inertiajs/react'
import { act, fireEvent, screen, waitFor } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import Edit from '../../../pages/stays/edit'
import New from '../../../pages/stays/new'
import { renderPage } from '../../../test/render_page'
import { check, hasText, nextPeriod, originChoices, originOf, spaceSummary, start, takenNights, toggleAllNights, toggleNight, toParams, withArrival, withDates, withOrigin } from './model'
import type { Initial, Live, StayFormProps } from './types'

afterEach(() => {
  vi.restoreAllMocks()
  vi.unstubAllGlobals()
})

const blank: Initial = {
  customer: null, arrivalDate: '', departureDate: '', arrivalTime: '', departureTime: '', adults: '', children: '', dogsCount: '', groupName: '', category: '',
  roomsMode: false, lodgingId: '', roomIds: [], lodgingNights: [], extraLodging: false, spaces: [[], [], []], halls: [], spacesNote: '', nights: [[], [], [], []],
  linenSingle: '', linenDouble: '', linenIncluded: false, activities: [], meals: [], terraces: [], source: 'manual', platform: 'web', status: 'pending',
  internalNotes: '', publicNotes: '', priceOverrideCents: null, invoiceStatus: 'none',
}
const alice = { id: 7, name: 'Alice Martin', email: 'alice@example.com', phone: null }
const values = (overrides: Partial<Initial> = {}) => start({ ...blank, customer: alice, ...overrides }, '')
// Du jeudi 1er au dimanche 4 octobre 2026.
const thursday = { arrivalDate: '2026-10-01', departureDate: '2026-10-04' }
const nights = ['2026-10-01', '2026-10-02', '2026-10-03']

describe('Les nuits', () => {
  it('cochent vendredi et samedi ensemble, sauf si l’autre est prise', () => {
    expect(toggleNight([], 1, '5', nights, undefined)).toEqual(['', '5', '5'])
    expect(toggleNight([], 2, '5', nights, [true, false, true])).toEqual(['', '', '5'])
    expect(toggleNight(['', '5', '5'], 1, '5', nights, undefined)).toEqual(['', '', '5'])
  })

  it('se prennent toutes d’un geste, puis se rendent', () => {
    expect(toggleAllNights([], '5', nights, [false, true, true])).toEqual(['', '5', '5'])
    expect(toggleAllNights(['4', '5', '5'], '5', nights, [false, true, true])).toEqual(['4', '', ''])
  })

  it('disent lesquelles sont déjà prises', () => {
    expect(takenNights(values({ ...thursday, lodgingNights: ['5', '5', ''] }), { 5: [true, false, false] })).toEqual(['2026-10-02'])
    expect(takenNights(values({ ...thursday, roomsMode: true, lodgingNights: ['5'] }), { 5: [false] })).toEqual([])
  })
})

describe('Les dates et les espaces', () => {
  it('garde la durée quand l’arrivée passe après le départ', () => {
    expect(withArrival(values(thursday), '2026-10-10')).toEqual({ arrivalDate: '2026-10-10', departureDate: '2026-10-13' })
  })

  it('range dans la grille les espaces notés un par un, et garde les autres', () => {
    const outside = { kind: 'cuisine_pro', date: '2026-11-01', period: 'soiree' }
    const change = withDates(values({ halls: [{ kind: 'petite_salle', date: '2026-10-02', period: 'journee' }, outside] }), thursday)
    expect(change.spaces).toEqual([[], ['', 'journee'], []])
    expect(change.halls).toEqual([outside])
  })

  it('passe d’une période à l’autre et le dit en clair', () => {
    expect(['', 'journee', 'demi_journee', 'soiree', 'journee_et_soiree'].map(nextPeriod)).toEqual(['journee', 'demi_journee', 'soiree', 'journee_et_soiree', ''])
    expect(spaceSummary(['journee', 'journee_et_soiree'], nights)).toBe('2 journées, 1 soirée, jeu 1/10 au ven 2/10')
  })
})

describe('Ce qui part à Rails', () => {
  it('suit les dates : une valeur par nuit, une par jour, départ compris', () => {
    const { lodging_night_ids, space_slots, per_night_resources } = toParams(
      values({ ...thursday, lodgingNights: ['5', '5', '5', '5'], spaces: [['journee'], [], []], nights: [['4'], [], [], []] }),
      { deposit: '', creating: false },
    ) as Record<string, any>
    expect(lodging_night_ids).toEqual(['5', '5', '5'])
    expect(space_slots.grande_salle).toEqual(['journee', '', '', ''])
    expect(per_night_resources.tente).toEqual(['4', '0', '0'])
  })

  it('retient ce que Rails écarterait en silence', () => {
    const errors = check(values({ customer: null, roomsMode: true, meals: [{ id: '', kind: '', moment: '', date: '', people: '0', notes: '' }], terraces: [{ date: '', people: '' }] }))
    expect(Object.keys(errors)).toEqual(['customer', 'lodgingId', 'meals.0.kind', 'meals.0.people', 'terraces.0.date', 'terraces.0.people'])
  })

  it('dit l’origine en un choix, la plateforme d’abord', () => {
    expect(originOf({ source: 'manual', platform: 'web' })).toBe('manual')
    expect(originOf({ source: 'reservation', platform: 'direct' })).toBe('site')
    expect(originOf({ source: 'tally_legacy', platform: 'web' })).toBe('site')
    expect(originOf({ source: 'reservation', platform: 'airbnb' })).toBe('airbnb')
    expect(originChoices({ source: 'manual', platform: 'web' }).map(({ value }) => value)).toEqual(['manual', 'site', 'airbnb', 'bookingdotcom'])
    expect(originChoices({ source: 'ota', platform: 'web' }).map(({ value }) => value)).toContain('ota')
  })

  it('range l’origine choisie, et rend les valeurs de départ quand on y revient', () => {
    const old = { source: 'tally_legacy', platform: 'direct' }
    expect(withOrigin(old, 'airbnb')).toEqual({ source: 'ota', platform: 'airbnb' })
    expect(withOrigin(old, 'manual')).toEqual({ source: 'manual', platform: 'web' })
    expect(withOrigin(old, 'site')).toEqual(old)
  })

  it('sait si une note contient quelque chose', () => {
    expect(['', '<p><br></p>', '<p>&nbsp;</p>'].map(hasText)).toEqual([false, false, false])
    expect(['<p>Clé au bar</p>', '<action-text-attachment sgid="x"></action-text-attachment>'].map(hasText)).toEqual([true, true])
  })
})

const live = (overrides: Partial<Live> = {}): Live => ({ arrivalDate: null, departureDate: null, freeNights: {}, roomsFree: null, quote: null, ...overrides })
const props = (overrides: Partial<StayFormProps> = {}): StayFormProps => ({
  initial: blank, live: live(), returnTo: null, copy: null,
  options: {
    lodgings: [{ value: '5', label: 'La Hulotte', hint: null, rooms: [] }], extra: null,
    spaces: [{ value: 'grande_salle', label: 'Grande salle', hint: '' }, { value: 'petite_salle', label: 'Petite salle', hint: '' }, { value: 'cuisine_pro', label: 'Cuisine pro', hint: '' }],
    experiences: [{ value: '7', label: 'Balade avec les ânes' }], mealKinds: [{ value: 'buffet', label: 'Buffet' }], mealMoments: [], categories: [], statuses: [{ value: 'pending', label: 'En attente' }], invoices: [{ value: 'none', label: 'Non requise' }],
  },
  rates: { tente: 750, van: 1500, hamacSimple: null, hamacDouble: null, linenSingle: 1000, linenDouble: 2000, terrace: 250 },
  editor: { directUploadUrl: '/up', blobUrlTemplate: '/blob/:signed_id/:filename' },
  urls: { submit: '/stays', quote: '/stays/quote', customers: '/customers/search', index: '/stays', back: '/stays' },
  ...overrides,
})
const press = (name: string | RegExp) => fireEvent.click(screen.getByRole('button', { name }))
const text = () => document.body.textContent?.replace(/\s/g, ' ')
const answer = (body: unknown) => vi.fn(async () => new Response(JSON.stringify(body), { status: 200, headers: { 'Content-Type': 'application/json' } }))

describe('Le formulaire d’un séjour', () => {
  it('ne part pas sans client', () => {
    const visit = vi.spyOn(router, 'visit').mockImplementation(() => {})
    renderPage(New, props())
    press('Créer le séjour')
    expect(visit).not.toHaveBeenCalled()
    expect(text()).toContain('Choisis un client, ou crée-le.')
  })

  it('crée un nouveau client à partir du nom cherché, et exige le nom d’une organisation', async () => {
    vi.stubGlobal('fetch', answer([]))
    const visit = vi.spyOn(router, 'visit').mockImplementation(() => {})
    renderPage(New, props())
    fireEvent.change(screen.getByLabelText('Chercher un client'), { target: { value: 'Zoé Van Loo' } })
    press('Nouveau client')
    expect((screen.getByLabelText('Nom') as HTMLInputElement).value).toBe('Van Loo')
    fireEvent.click(screen.getByLabelText('Organisation'))
    press('Créer le séjour')
    expect(visit).not.toHaveBeenCalled()
    fireEvent.change(screen.getByLabelText('Nom de l’organisation'), { target: { value: 'Les Abeilles' } })
    press('Créer le séjour')
    expect(visit).toHaveBeenCalledWith('/stays', expect.objectContaining({
      method: 'post',
      data: { stay: expect.objectContaining({ customer_mode: 'new', new_customer: expect.objectContaining({ first_name: 'Zoé', customer_type: 'organization', organization_name: 'Les Abeilles' }) }) },
    }))
  })

  it('montre une note à la fois, et dit laquelle est remplie', () => {
    renderPage(New, props({ initial: { ...blank, publicNotes: '<p>Bienvenue</p>' } }))
    const [internal, client] = screen.getAllByRole('tab')
    expect([internal.textContent, client.textContent]).toEqual(['InterneVide', 'ClientRemplie'])
    fireEvent.click(client)
    expect(screen.getByRole('tabpanel').getAttribute('aria-labelledby')).toBe(client.id)
  })

  it('choisit l’arrivée puis le départ dans le même calendrier', () => {
    renderPage(New, props({ initial: { ...blank, ...thursday, customer: alice }, live: live(thursday) }))
    fireEvent.click(screen.getByLabelText('Arrivée'))
    press('Lundi 5 octobre 2026')
    press('Mercredi 4 novembre 2026')
    expect(screen.queryByRole('dialog')).toBeNull()
    expect(screen.getByLabelText('Arrivée').textContent).toBe('Lun 5 oct 2026')
    expect(screen.getByLabelText('Départ').textContent).toBe('Mer 4 nov 2026')
    expect(text()).toContain('30 nuits')
  })

  it('ajoute une activité au jour et à l’heure convenus, confirmée ou non', async () => {
    vi.stubGlobal('fetch', answer(live(thursday)))
    const visit = vi.spyOn(router, 'visit').mockImplementation(() => {})
    const saved = { availabilityId: '12', experienceId: '7', date: thursday.arrivalDate, startsAt: '10h', participants: '4', status: 'confirmed' as const, name: 'Balade avec les ânes', settled: true }
    renderPage(New, props({ initial: { ...blank, ...thursday, customer: alice, activities: [saved] }, live: live(thursday) }))
    expect(text()).toContain('jeu 1/10 à 10h')
    await act(async () => press('Ajouter une activité'))
    press('Créer le séjour')
    expect(visit).not.toHaveBeenCalled()
    expect(text()).toContain('Choisis une activité.')
    expect(text()).toContain('Écris l’heure : 10h, 10h30.')

    const filled = { ...saved, availabilityId: '', startsAt: '14h30', name: null, settled: false }
    expect(toParams({ ...start(blank, ''), activities: [saved, filled] }, { deposit: '', creating: true }).experiences).toEqual([
      { availability_id: '12', participants: '4', status: 'confirmed' },
      { experience_id: '7', date: thursday.arrivalDate, starts_at: '14h30', participants: '4', status: 'confirmed' },
    ])
  })

  it('redemande le devis à Rails et propose l’acompte', async () => {
    const quote = { totalCents: 80000, depositCents: 24000, lines: [{ label: 'La Hulotte, 3 nuits', amountCents: 80000 }] }
    const fetch = answer(live({ ...thursday, freeNights: { 5: [true, true, true] }, quote }))
    vi.stubGlobal('fetch', fetch)
    renderPage(New, props({ initial: { ...blank, ...thursday, customer: alice }, live: live(thursday) }))
    await act(async () => press('La Hulotte, toutes les nuits'))
    await waitFor(() => expect(text()).toContain('800,00 €'))
    expect(fetch).toHaveBeenCalledTimes(1)
    fireEvent.click(screen.getByLabelText('Créer un paiement en attente'))
    expect((screen.getByLabelText('Montant du paiement') as HTMLInputElement).value).toBe('240')
  })

  it('garde toute la saisie quand Rails refuse, et montre pourquoi', async () => {
    vi.stubGlobal('fetch', answer(live()))
    vi.spyOn(router, 'visit').mockImplementation((_, options) => {
      options?.onError?.({ base: 'La Hulotte n’est plus libre.' })
      options?.onFinish?.({} as never)
    })
    renderPage(New, props({ initial: { ...blank, customer: alice } }))
    fireEvent.change(screen.getByLabelText('Nom du groupe'), { target: { value: 'Les Hiboux' } })
    await act(async () => press('Créer le séjour'))
    expect(text()).toContain('La Hulotte n’est plus libre.')
    expect((screen.getByLabelText('Nom du groupe') as HTMLInputElement).value).toBe('Les Hiboux')
  })

  it('demande de forcer une nuit déjà prise', () => {
    renderPage(New, props({ initial: { ...blank, ...thursday, customer: alice, lodgingNights: ['5', '', ''] }, live: live({ ...thursday, freeNights: { 5: [false, true, true] } }) }))
    expect(text()).toContain('Déjà prise : jeu 1/10.')
    const force = screen.getByLabelText('Réserver quand même') as HTMLInputElement
    fireEvent.click(force)
    expect((screen.getByLabelText('Enregistrer même si ce n’est plus libre') as HTMLInputElement).checked).toBe(true)
  })
})

describe('La modification d’un séjour', () => {
  it('revient d’où l’on venait, qu’on enregistre, annule ou supprime', async () => {
    const visit = vi.spyOn(router, 'visit').mockImplementation(() => {})
    const stay = { id: 3, name: 'Alice Martin', url: '/stays/3', status: { kind: 'ok' as const, label: 'Confirmé' }, canceled: false, origin: null, duplicateUrl: '/stays/new?duplicate_from=3' }
    renderPage(Edit, { ...props({ initial: { ...blank, customer: alice }, stay, returnTo: '/payments', urls: { ...props().urls, submit: '/stays/3', back: '/payments' } }), stay })
    expect(screen.getByRole('link', { name: 'Annuler' }).getAttribute('href')).toBe('/payments')
    press('Enregistrer')
    expect(visit).toHaveBeenLastCalledWith('/stays/3', expect.objectContaining({ method: 'patch', data: expect.objectContaining({ return_to: '/payments' }) }))
    press('Supprimer')
    const buttons = await screen.findAllByRole('button', { name: /Supprimer/ })
    await act(async () => { fireEvent.click(buttons[buttons.length - 1]) })
    expect(visit).toHaveBeenLastCalledWith('/stays/3', expect.objectContaining({ method: 'delete', data: { return_to: '/payments' } }))
  })
})
