import { router } from '@inertiajs/react'
import { fireEvent, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import { renderPage } from '../../../test/render_page'
import Show, { type Props } from './show'

const file = (id: number, name: string): Props['files'][number] => ({
  id,
  name,
  url: `/documents/fichiers/${id}`,
  downloadUrl: `/documents/fichiers/${id}/telecharger`,
  icon: { kind: 'pdf', badge: 'PDF', thumb: null },
  kindLabel: 'PDF',
  size: '12 ko',
  detail: 'PDF · ajouté hier',
  fresh: false,
})

const props: Props = {
  folder: null,
  summary: '1 dossier et 2 fichiers (24 ko).',
  folders: [{ id: 9, name: 'Contrats', url: '/documents/dossiers/9', detail: 'Vide' }],
  files: [file(1, 'Bail.pdf'), file(2, 'Charte.pdf')],
  query: '',
  searching: false,
  sort: 'name',
  path: [],
  tree: { nodes: [{ id: 9, name: 'Contrats', url: '/documents/dossiers/9', count: 0, children: [] }], rootCount: 2, trashCount: 0 },
  maxSize: 1000,
  canWrite: true,
  urls: { root: '/documents', trash: '/documents/corbeille', folders: '/documents/dossiers', upload: '/documents/fichiers', write: '/documents/fichiers/nouveau', move: '/documents/deplacer', throw: '/documents/jeter' },
}

const sized = (name: string, bytes: number) => new File(['x'.repeat(bytes)], name, { type: 'application/pdf' })
const pick = (files: File[]) => fireEvent.change(screen.getByLabelText('Fichiers à envoyer'), { target: { files } })

afterEach(() => vi.restoreAllMocks())

describe('Un dossier des Documents', () => {
  it('envoie les fichiers sous le nom que Rails lit comme une liste', () => {
    const post = vi.spyOn(router, 'post').mockImplementation(() => {})
    renderPage(Show, props)
    pick([sized('a.pdf', 10), sized('b.pdf', 10)])

    const [url, data] = post.mock.calls[0] as [string, FormData]
    expect(url).toBe('/documents/fichiers')
    expect(data.getAll('files[]').map((sent) => (sent as File).name)).toEqual(['a.pdf', 'b.pdf'])
    expect(data.get('folder_id')).toBe('')
  })

  it('écarte un fichier trop lourd, et le dit', () => {
    const post = vi.spyOn(router, 'post').mockImplementation(() => {})
    renderPage(Show, props)
    pick([sized('film.pdf', 2000)])

    expect(post).not.toHaveBeenCalled()
    expect(screen.getByText(/film\.pdf : trop lourd/)).toBeTruthy()
  })

  it('« Tout choisir » coche les fichiers, et les jette d’un geste', () => {
    const visit = vi.spyOn(router, 'visit').mockImplementation(() => {})
    renderPage(Show, props)
    fireEvent.click(screen.getByLabelText('Tout choisir'))
    fireEvent.click(screen.getByRole('button', { name: 'Mettre à la corbeille' }))

    expect(visit.mock.calls[0]).toMatchObject(['/documents/jeter', { method: 'post', data: { folder_ids: [], file_ids: [1, 2] } }])
  })

  it('crée un document dans le dossier ouvert', () => {
    const visit = vi.spyOn(router, 'visit').mockImplementation(() => {})
    renderPage(Show, { ...props, folder: { id: 9, name: 'Contrats', url: '/documents/dossiers/9' }, path: [{ id: 9, name: 'Contrats', url: '/documents/dossiers/9' }] })
    fireEvent.click(screen.getByRole('button', { name: 'Nouveau document' }))
    fireEvent.change(screen.getByLabelText('Nom du document'), { target: { value: 'Procédure' } })
    fireEvent.click(screen.getByRole('button', { name: 'Créer et écrire' }))

    expect(visit.mock.calls[0]).toMatchObject(['/documents/fichiers/nouveau', { method: 'post', data: { name: 'Procédure', folder_id: 9 } }])
  })

  it('sans droit d’écriture, on consulte et on télécharge seulement', () => {
    renderPage(Show, { ...props, canWrite: false })

    expect(screen.queryByText('Envoyer des fichiers')).toBeNull()
    expect(screen.queryByText('Nouveau document')).toBeNull()
    expect(screen.queryByLabelText('Choisir Bail.pdf')).toBeNull()
    expect(screen.getByRole('button', { name: 'Télécharger Bail.pdf' })).toBeTruthy()
  })
})
