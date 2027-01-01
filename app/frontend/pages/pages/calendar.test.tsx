import { router } from '@inertiajs/core'
import { fireEvent, render, screen, within } from '@testing-library/react'
import { afterEach, expect, it, vi } from 'vitest'

import type { AgendaProps, Cell, RibbonData, Week } from '../../components/agenda/types'
import Calendar from './calendar'

const { visit, link } = vi.hoisted(() => ({ visit: vi.fn(), link: vi.fn() }))
const submit = vi.spyOn(router, 'post').mockImplementation(() => undefined)

vi.mock('@inertiajs/react', async (original) => ({
  ...(await original<object>()),
  Head: () => null,
  // On garde ce que la page demande à Inertia, et un clic aboutit tout de suite.
  Link: ({ children, except, onSuccess, preserveState: _state, preserveScroll: _scroll, ...rest }: Record<string, unknown>) => (
    <a
      {...rest}
      onClick={(event) => {
        event.preventDefault()
        link(rest.href, except)
        ;(onSuccess as (() => void) | undefined)?.()
      }}
    >
      {children as string}
    </a>
  ),
  router: { visit },
}))

afterEach(() => vi.clearAllMocks())

const NOTE = { id: 7, body: 'Clés au bar', color: 'pink', type: 'Activités', date: '2026-10-21', dayLabel: 'mercredi 21 octobre', url: '/notes/7' }
const STAY: RibbonData = {
  key: 'stay-12-5', title: 'Famille Exemple', detail: '4 pers.', status: 'pre', family: 'lodging', icon: 'bed', platform: 'airbnb',
  start: 5, span: 6, lane: 0, rows: 1, house: [], halls: [], contLeft: false, contRight: true, label: 'Famille Exemple, via Airbnb, Pré-confirmé', href: '/stays/12',
  stay: { id: 12, label: 'Famille Exemple', dates: '21 → 24 oct.' },
}

const week = (first: number, ribbons: RibbonData[] = []): Week => ({
  label: `Semaine du ${first} octobre`,
  lanes: ribbons.length,
  ribbons,
  free: [],
  days: Array.from({ length: 7 }, (_, index): Cell => {
    const number = first + index
    const date = `2026-10-${String(number).padStart(2, '0')}`
    return { date, number, short: 'Lun', label: `Jour ${number}`, today: false, out: false, href: `/?jour=${date}`, watch: null, watchers: [], notes: number === 21 ? [NOTE] : [] }
  }),
})

const props = (over: Partial<AgendaProps> = {}): AgendaProps => ({
  month: '2026-10-01',
  title: 'Octobre 2026',
  jump: [{ label: 'Oct.', title: 'Octobre 2026', href: '/?date=2026-10-01', current: true }],
  weeks: [week(12), week(19, [STAY])],
  pastWeeks: 0,
  airbnb: { reservations: [], problem: null, settingsUrl: null },
  selected: '2026-10-21',
  opened: false,
  day: {
    date: '2026-10-21', title: 'Mercredi 21 octobre', tag: null, free: 'Balsamine',
    watch: { label: 'Veille : personne', watchers: [], backups: [], more: 0 },
    groups: [{ title: 'Arrivées', entries: [{ label: 'Famille Exemple · 16h', stayUrl: '/stays/12', people: 4 }] }],
    spaces: [], meals: [], notes: [NOTE], sheetUrl: '/jour', newStayUrl: '/stays/new?date=2026-10-21',
  },
  strip: { title: 'Octobre 2026', previous: '/?jour=2026-10-14', next: '/?jour=2026-10-28', days: [] },
  list: [],
  noteTypes: [{ value: 'pink', label: 'Activités' }, { value: 'yellow', label: 'Nettoyages' }],
  urls: { newNote: '/notes' },
  merge: { setup: '/a', preview: '/b', commit: '/c' },
  ...over,
})

const isOpen = () => screen.queryByRole('complementary', { name: 'Le jour choisi' }) !== null

it('pose la bande sur ses demi-journées, ouvre la fiche et se laisse choisir en mode fusion', () => {
  render(<Calendar {...props()} />)

  const ribbon = screen.getByRole('link', { name: /via Airbnb/ })
  expect(ribbon.style.gridColumn).toBe('6 / span 6')
  expect([...ribbon.classList]).toEqual(['ui-rib', 'ui-rib-pre', 'ui-rib-k-lodging', 'is-cr'])
  expect(ribbon.dataset.openStay).toBe('')

  fireEvent.click(screen.getByRole('button', { name: 'Fusionner des séjours' }))
  const choice = screen.getByRole('button', { name: /via Airbnb/ })
  expect(choice.dataset.openStay).toBeUndefined()
  fireEvent.click(choice)
  expect(choice.getAttribute('aria-pressed')).toBe('true')
  const bar = screen.getByRole('region', { name: /sélection/i })
  expect(within(bar).getByText(/Famille Exemple · 21 → 24 oct\./)).toBeTruthy()
  expect(within(bar).getByRole<HTMLButtonElement>('button', { name: 'Choisis au moins 2 séjours' }).disabled).toBe(true)

  fireEvent.keyDown(window, { key: 'Escape' })
  expect(screen.queryByRole('region', { name: /sélection/i })).toBeNull()
  expect(screen.getByRole('link', { name: /via Airbnb/ })).toBeTruthy()
})

it('ouvre le tiroir quand on choisit un jour, sans redemander la grille, et le ferme par Échap', () => {
  render(<Calendar {...props()} />)
  expect(isOpen()).toBe(false)

  fireEvent.click(screen.getByRole('link', { name: 'Jour 22' }))
  expect(link).toHaveBeenCalledWith('/?jour=2026-10-22', ['weeks', 'airbnb', 'merge'])
  expect(isOpen()).toBe(true)

  fireEvent.keyDown(window, { key: 'Escape' })
  expect(isOpen()).toBe(false)
})

it('montre le tiroir d’office quand l’adresse nomme un jour, et le ferme par sa croix', () => {
  render(<Calendar {...props({ opened: true })} />)
  expect(isOpen()).toBe(true)

  fireEvent.click(screen.getByRole('button', { name: 'Fermer le détail du jour' }))
  expect(isOpen()).toBe(false)
})

it('replie les semaines passées derrière un bouton', () => {
  render(<Calendar {...props({ pastWeeks: 1 })} />)
  expect(screen.queryByRole('region', { name: 'Semaine du 12 octobre' })).toBeNull()

  fireEvent.click(screen.getByRole('button', { name: 'Afficher la semaine précédente' }))
  expect(screen.getByRole('region', { name: 'Semaine du 12 octobre' })).toBeTruthy()
})

it('corrige une note depuis son post-it', () => {
  const { container } = render(<Calendar {...props()} />)

  fireEvent.click(container.querySelector('button.ui-ag-dnote')!)
  const dialog = screen.getByRole('dialog', { name: 'Note du jour' })
  expect(within(dialog).getByRole<HTMLTextAreaElement>('textbox', { name: 'Note' }).value).toBe('Clés au bar')
  expect(within(dialog).getByRole('button', { name: 'Supprimer' })).toBeTruthy()
})

it('écrit une note depuis le jour, sans ouvrir le tiroir', () => {
  render(<Calendar {...props()} />)

  fireEvent.click(screen.getByRole('button', { name: 'Ajouter une note, jour 23' }))
  const dialog = screen.getByRole('dialog', { name: 'Nouvelle note' })
  expect(within(dialog).getByText('Jour 23')).toBeTruthy()
  expect(isOpen()).toBe(false)
  expect(link).not.toHaveBeenCalled()

  fireEvent.change(within(dialog).getByRole('textbox', { name: 'Note' }), { target: { value: 'Livraison de bois' } })
  expect(within(dialog).getByRole<HTMLInputElement>('radio', { name: 'Nettoyages' }).checked).toBe(true)
  fireEvent.click(within(dialog).getByRole('radio', { name: 'Activités' }))
  fireEvent.click(within(dialog).getByRole('button', { name: 'Enregistrer' }))
  expect(submit).toHaveBeenCalledWith('/notes', { note: { body: 'Livraison de bois', color: 'pink', date: '2026-10-23' } }, expect.anything())
})

it('en lecture seule, montre les notes sans rien proposer', () => {
  const readOnly = { ...NOTE, url: null }
  const base = props()
  const { container } = render(
    <Calendar
      {...base}
      opened
      noteTypes={[]}
      urls={{ newNote: null }}
      merge={null}
      day={{ ...base.day, notes: [readOnly], newStayUrl: null }}
      weeks={[{ ...week(19), days: week(19).days.map((day) => ({ ...day, notes: day.notes.length > 0 ? [readOnly] : [] })) }]}
    />,
  )

  expect(container.querySelector('.ui-ag-dnote')!.textContent).toBe('Clés au bar')
  expect(container.querySelector('button.ui-postit, .ui-postit button')).toBeNull()
  expect(screen.queryByRole('button', { name: 'Note' })).toBeNull()
  expect(screen.queryByRole('button', { name: /Ajouter une note/ })).toBeNull()
  expect(screen.queryByRole('link', { name: 'Séjour ce jour-là' })).toBeNull()
  expect(screen.queryByText('Fusionner des séjours')).toBeNull()
})

it('signale le jour actuel par un onglet, même quand un autre jour est choisi', () => {
  const current = week(19)
  current.days[3] = { ...current.days[3], today: true }
  const { container } = render(<Calendar {...props({ weeks: [week(12), current] })} />)

  expect(screen.getByRole('link', { name: 'Aujourd’hui · Jour 22' }).getAttribute('aria-current')).toBe('date')
  const tabs = container.querySelectorAll<HTMLElement>('.ui-ag-now')
  expect(tabs).toHaveLength(1)
  expect(tabs[0].closest<HTMLElement>('.ui-ag-week')?.style.getPropertyValue('--today')).toBe('3')
})

it('montre sur la ligne « Airbnb » ce qui manque et ce qui a d’autres dates', () => {
  const reservation = { id: 1, start: '2026-10-21', end: '2026-10-23', title: 'La Hulotte', status: 'missing' as const, statusLabel: 'À encoder', code: 'HMAAA', label: 'Airbnb, La Hulotte, À encoder', stayUrl: null, url: 'https://www.airbnb.com/hosting/reservations/details/HMAAA' }
  const moved = { ...reservation, id: 2, start: '2026-10-23', end: '2026-10-28', title: 'Tiny house', status: 'dates' as const, statusLabel: 'Dates différentes', label: 'Airbnb, Tiny house, Dates différentes', stayUrl: '/stays/12', url: '/bookings/3' }
  render(<Calendar {...props({ airbnb: { reservations: [reservation, moved], problem: 'Airbnb ne donne plus de nouvelles', settingsUrl: '/lodgings' } })} />)

  // Rien la semaine du 12 : une seule ligne.
  const line = within(screen.getByRole('group', { name: 'Réservations Airbnb' }))
  const missing = line.getByRole('link', { name: /À encoder/ })
  // Mercredi après-midi → vendredi matin ; la suivante part l'après-midi même, sur la même rangée.
  expect(missing.style.gridColumn).toBe('6 / span 4')
  expect(missing.getAttribute('target')).toBe('_blank')
  const other = line.getByRole('link', { name: /Dates différentes/ })
  expect(other.style.gridColumn).toBe('10 / span 5')
  expect(other.style.gridRow).toBe('1')
  expect(other.classList.contains('is-cr')).toBe(true)
  expect(other.getAttribute('href')).toBe('/stays/12')
  expect(screen.getByText('Airbnb ne donne plus de nouvelles')).toBeTruthy()
})

it('dit sur téléphone qui veille chaque jour, et qui est en renfort au clic', () => {
  const person = (name: string) => ({ name, initials: name[0], tone: 'y', photoUrl: null })
  const day = (date: string, title: string, watch: AgendaProps['list'][number]['watch']) => ({ date, title, watch, entries: [] })
  render(<Calendar {...props({ list: [
    day('2026-10-21', 'mercredi 21', { watchers: [person('Olivier')], backups: [person('Steph'), person('Lily')] }),
    day('2026-10-22', 'jeudi 22', { watchers: [], backups: [] }),
  ] })} />)

  const button = screen.getByRole('button', { name: /^Veille : Olivier/ })
  expect(button.getAttribute('aria-expanded')).toBe('false')
  const panel = document.getElementById(button.getAttribute('aria-controls')!)!
  expect(panel.hidden).toBe(true)

  fireEvent.click(button)
  expect(button.getAttribute('aria-expanded')).toBe('true')
  expect(panel.hidden).toBe(false)
  expect(within(panel).getByText('Steph')).toBeTruthy()
  expect(within(panel).getByText('Lily')).toBeTruthy()

  const nobody = screen.getByRole('button', { name: /^Veille : Personne/ })
  fireEvent.click(nobody)
  expect(within(document.getElementById(nobody.getAttribute('aria-controls')!)!).getByText('Personne')).toBeTruthy()
})

it('donne au Grand-Duc ses deux lignes et montre, à la Hulotte seule, la Chevêche vide', () => {
  const hulotte = { ...STAY, key: 'h', title: 'En haut', detail: 'Hulotte seule', family: 'hulotte', house: [true, false] }
  const tout = { ...STAY, key: 'g', title: 'Partout', detail: 'Grand-Duc entier', family: 'grandduc', start: 11, span: 2, rows: 2, house: [true, true] }
  const free = [{ name: 'Chevêche', lane: 1, start: 0, span: 11 }]
  const { container } = render(<Calendar {...props({ weeks: [{ ...week(19, [hulotte, tout]), lanes: 2, free }] })} />)

  const band = (title: string) => within(container.querySelector('.ui-ag-lanes') as HTMLElement).getByText(title).closest('.ui-rib') as HTMLElement
  expect(band('Partout').style.gridRow).toBe('1 / span 2')
  expect(band('Partout').querySelectorAll('.ui-house .is-on')).toHaveLength(2)
  expect(band('En haut').querySelectorAll('.ui-house .is-on')).toHaveLength(1)
  expect(screen.getByText('Chevêche libre').style.gridRow).toBe('2')
})

it('dessine les deux salles, pleine = réservée, et la Tiny house', () => {
  const salle = { ...STAY, key: 's', title: 'Atelier', detail: 'Petite Salle', family: 'room', icon: null, halls: [true, false] }
  const cabane = { ...STAY, key: 't', title: 'Cabane', detail: 'Tiny house', family: 'tiny', lane: 1 }
  const { container } = render(<Calendar {...props({ weeks: [{ ...week(19, [salle, cabane]), lanes: 2 }] })} />)

  const band = (title: string) => within(container.querySelector('.ui-ag-lanes') as HTMLElement).getByText(title).closest('.ui-rib') as HTMLElement
  expect([...band('Atelier').querySelectorAll('.ui-house path')].map((hall) => hall.classList.contains('is-on'))).toEqual([true, false])
  expect(band('Cabane').querySelector('.ui-house')).toBeTruthy()
})
