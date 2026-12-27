import { fireEvent, render, screen } from '@testing-library/react'
import { beforeEach, expect, test, vi } from 'vitest'

const { post, visit } = vi.hoisted(() => ({ post: vi.fn(), visit: vi.fn() }))
vi.mock('@inertiajs/react', async (load) => ({ ...(await load<object>()), Head: () => null, router: { post, visit, on: () => () => {} } }))

import Day, { type Props } from './day'

const person = { name: 'Camille Renard', initials: 'CR', tone: 'g', photoUrl: null }
const props: Props = {
  date: '2026-12-27',
  title: 'Dimanche 27 décembre 2026',
  today: false,
  editable: true,
  roles: [{ id: 4, name: 'Veilleur·euse', people: [{ id: 2, person, state: 'backup', phone: false }] }],
  note: { html: null, source: '', url: '/watchman_notes', saved: false, editor: { directUploadUrl: '/up', blobUrlTemplate: '/blob' } },
  lodgings: [{ id: 1, name: 'Le Grand-Duc', free: true }],
  floors: [{ label: 'Rez-de-chaussée', rooms: [
    { id: 1, name: 'Lavande', detail: null, photoUrl: null, taken: [{ name: 'Les Randonneurs', detail: '2 adultes', stay: true, url: '/stays/9', payment: null }] },
    { id: 2, name: 'Patio', detail: null, photoUrl: null, taken: [] },
  ] }],
  spaces: [],
  urls: { previous: '/a', next: '/b', today: '/c', agenda: '/', roles: '/human_roles' },
}

beforeEach(() => vi.clearAllMocks())

test('dit qui occupe une chambre et ouvre son séjour en panneau', () => {
  render(<Day {...props} />)

  const link = screen.getByRole('link', { name: 'Les Randonneurs' })
  expect(link.getAttribute('href')).toBe('/stays/9')
  expect(link.getAttribute('data-action')).toBe('stay-details#open')
  expect(screen.getByText('1 chambre sur 2 et 0 espace sur 0 occupés.')).toBeTruthy()
})

test('un clic sur une personne fait avancer son rôle', () => {
  render(<Day {...props} />)

  fireEvent.click(screen.getByRole('button', { name: 'Camille Renard, Veilleur·euse : en renfort' }))

  expect(post).toHaveBeenCalledWith('/human_roles', { role_id: 4, human_id: 2, date: '2026-12-27' }, expect.anything())
})

test('en lecture seule, rien ne se change', () => {
  render(<Day {...props} editable={false} />)

  expect(screen.queryByRole('button', { name: /Camille/ })).toBeNull()
  expect(screen.queryByRole('button', { name: /note/ })).toBeNull()
})
