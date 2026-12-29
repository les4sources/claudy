import { fireEvent, screen, waitFor, within } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import type { Table } from '../../../components/guide_tables/types'
import { renderPage } from '../../../test/render_page'
import Show, { type Props } from './show'

const table: Table = {
  id: 7,
  title: 'Transmission Mag et Seb',
  description: 'Il est à compléter par tous les sourciers.',
  columns: [
    { id: 'pole', name: 'Service/pôle', type: 'select', options: [{ label: 'technique', tint: 'blue' }], width: 170 },
    { id: 'theme', name: 'Thématique', type: 'text', options: [], width: 170 },
    { id: 'qui', name: 'Suivi actuel', type: 'person', options: [], width: 160 },
    { id: 'doc', name: 'Doc procédure', type: 'link', options: [], width: 200 },
  ],
  frozenColumns: 2,
  rows: [
    { id: 1, position: 1, values: { pole: 'technique', theme: 'chaufferie', qui: [3, 'Mag'], doc: 'guide:12' }, comments: [] },
    {
      id: 2,
      position: 2,
      values: { pole: 'technique', theme: 'électricité' },
      comments: [{ id: 9, author: { name: 'Michael', initials: 'M', tone: 'o', photoUrl: null }, body: 'Voir avec Seb', at: '17 décembre à 10:00' }],
    },
  ],
  editor: { name: 'Michael', initials: 'M', tone: 'o', photoUrl: null },
  editedOn: '17 décembre 2026',
  urls: {
    update: '/guide/tables/7',
    rows: '/guide/tables/7/rows',
    import: '/guide/tables/7/rows/import',
    destroyRows: '/guide/tables/7/rows/destroy_many',
    export: '/guide/tables/7/export',
  },
}

const props = (extra: Partial<Props> = {}): Props => ({
  section: { id: 11, title: 'Passation Mag & Seb', description: '', draft: false, readers: 'Lue par les Sourciers seulement' },
  chapters: [],
  otherSections: [{ title: 'Procédures', url: '/guide/chapters/1-procedures' }],
  tables: [table],
  people: [{ id: 3, name: 'Sébastien Durand', initials: 'SD', tone: 'b', photoUrl: null, active: true }],
  guidePages: [{ id: 12, title: 'La chaufferie', section: 'Passation Mag & Seb', url: '/guide/pages/12', empty: true }],
  canWrite: true,
  urls: {
    root: '/guide',
    drafts: '/guide/chapters/brouillons',
    publish: '/guide/chapters/11/publish',
    unpublish: '/guide/chapters/11/unpublish',
    editSection: '/guide/chapters/11/edit',
    newPage: '/guide/pages/new?chapter_id=11',
    reorderPages: '/guide/chapters/11/reorder_pages',
    createTable: '/guide/chapters/11/tables',
    preview: '/guide/tables/preview',
  },
  ...extra,
})

afterEach(() => vi.restoreAllMocks())

describe('une section du Guide avec un tableau', () => {
  it('montre le tableau, ses colonnes figées et ses cellules typées', () => {
    renderPage(Show, props())
    expect(screen.getByRole('heading', { name: /Transmission Mag et Seb/ })).toBeTruthy()
    expect(screen.getAllByRole('img', { name: 'Colonne figée' })).toHaveLength(2)
    const grid = screen.getByRole('table')
    expect(within(grid).getByText('Sébastien Durand')).toBeTruthy()
    expect(within(grid).getByText('La chaufferie')).toBeTruthy()
    expect(screen.getByText('2 lignes · 4 colonnes')).toBeTruthy()
    expect(screen.getByRole('link', { name: /Exporter/ }).getAttribute('href')).toBe('/guide/tables/7/export')
    // Le menu de droite liste le tableau.
    expect(screen.getByRole('link', { name: /Transmission Mag et Seb 2 lignes/ })).toBeTruthy()
  })

  it('allume la fenêtre pour les chapitres à écrire, seulement pour qui peut écrire', () => {
    const empty = { id: 1, number: 1, title: 'La chaufferie', url: '#', editUrl: '#', historyUrl: '#', html: null, editor: null, editedOn: null }
    const { unmount } = renderPage(Show, props({ chapters: [empty] }))
    expect(screen.getByText(/1 chapitre à écrire/)).toBeTruthy()
    unmount()
    renderPage(Show, props({ chapters: [empty], canWrite: false }))
    expect(screen.queryByText(/chapitre à écrire/)).toBeNull()
  })

  it('ouvre le menu d’une colonne, puis fige jusqu’à elle', async () => {
    const fetch = vi.spyOn(window, 'fetch').mockResolvedValue(new Response(JSON.stringify({ ...table, frozenColumns: 3 }), { status: 200 }))
    renderPage(Show, props())
    fireEvent.click(screen.getByRole('button', { name: /^Suivi actuel$/ }))
    fireEvent.click(await screen.findByRole('button', { name: /Figer jusqu’à cette colonne/ }))
    await waitFor(() => expect(fetch).toHaveBeenCalled())
    const [url, init] = fetch.mock.calls[0]
    expect(url).toBe('/guide/tables/7')
    expect(init?.method).toBe('PATCH')
    expect(JSON.parse(String(init?.body))).toMatchObject({ frozen_columns: 3 })
    await waitFor(() => expect(screen.getAllByRole('img', { name: 'Colonne figée' })).toHaveLength(3))
  })

  it('modifie une cellule de texte dans la grille', async () => {
    const saved = { ...table.rows[0], values: { ...table.rows[0].values, theme: 'chauffage' } }
    const fetch = vi.spyOn(window, 'fetch').mockResolvedValue(new Response(JSON.stringify(saved), { status: 200 }))
    renderPage(Show, props())
    fireEvent.click(screen.getByRole('button', { name: 'Thématique, ligne 1' }))
    const input = screen.getByRole('textbox', { name: 'Thématique, ligne 1' })
    fireEvent.change(input, { target: { value: 'chauffage' } })
    fireEvent.keyDown(input, { key: 'Enter' })
    await waitFor(() => expect(fetch).toHaveBeenCalledWith('/guide/tables/7/rows/1', expect.objectContaining({ method: 'PATCH' })))
    expect(JSON.parse(String(fetch.mock.calls[0][1]?.body))).toEqual({ values: { theme: 'chauffage' } })
    expect(await screen.findByText('chauffage')).toBeTruthy()
  })

  it('ouvre la fiche d’une ligne, avec ses commentaires', () => {
    renderPage(Show, props())
    fireEvent.click(screen.getByRole('button', { name: 'Ouvrir la ligne 2' }))
    const fiche = screen.getByRole('dialog', { name: 'technique' })
    expect(within(fiche).getByText('Ligne 2 sur 2')).toBeTruthy()
    expect(within(fiche).getByText('Voir avec Seb')).toBeTruthy()
    fireEvent.click(within(fiche).getByRole('button', { name: 'Ligne précédente' }))
    expect(within(screen.getByRole('dialog', { name: 'technique' })).getByText('Ligne 1 sur 2')).toBeTruthy()
  })

  it('reste en lecture pour qui ne modifie pas le Guide', () => {
    renderPage(Show, props({ canWrite: false }))
    expect(screen.queryByRole('button', { name: /Ajouter une ligne/ })).toBeNull()
    expect(screen.queryByRole('button', { name: /Ajouter un tableau/ })).toBeNull()
    expect(screen.queryByRole('button', { name: /Importer/ })).toBeNull()
    expect(within(screen.getByRole('table')).getByRole('link', { name: /La chaufferie/ }).getAttribute('href')).toBe('/guide/pages/12')
  })
})

describe('une section en brouillon', () => {
  it('le dit et propose de la publier, à la place de « Dépublier »', () => {
    const { section } = props()
    renderPage(Show, props({ section: { ...section, draft: true } }))
    expect(screen.getByText('Section en brouillon')).toBeTruthy()
    expect(screen.getByRole('button', { name: 'Publier la section' })).toBeTruthy()
    expect(screen.queryByRole('button', { name: 'Dépublier' })).toBeNull()
    expect(screen.getByRole('link', { name: 'Brouillons' }).getAttribute('href')).toBe('/guide/chapters/brouillons')
  })

  it('ne propose « Dépublier » qu’à qui écrit le Guide', () => {
    renderPage(Show, props())
    expect(screen.getByRole('button', { name: 'Dépublier' })).toBeTruthy()
  })

  it('ne propose rien à qui lit seulement', () => {
    renderPage(Show, props({ canWrite: false }))
    expect(screen.queryByRole('button', { name: 'Dépublier' })).toBeNull()
  })
})
