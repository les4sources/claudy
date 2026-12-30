import { fireEvent, screen } from '@testing-library/react'
import { describe, expect, it, vi } from 'vitest'

import { renderPage } from '../../../test/render_page'
import Show, { type Props } from './show'

vi.mock('../../../components/guide/MarkdownEditor', () => ({
  MarkdownEditor: ({ label, initial, onChange }: { label: string; initial: string; onChange: (text: string) => void }) => (
    <textarea aria-label={label} defaultValue={initial} onChange={(event) => onChange(event.target.value)} />
  ),
}))

const props: Props = {
  file: { id: 5, name: 'Soins.md', url: '/documents/fichiers/5', downloadUrl: '/documents/fichiers/5/download', exports: { pdf: '/documents/fichiers/5/telecharger/pdf', odt: '/documents/fichiers/5/telecharger/odt' }, icon: { kind: 'text', badge: 'MD', thumb: null }, kindLabel: 'Markdown', size: '1 ko', detail: 'Markdown · ajouté hier' },
  viewer: 'markdown',
  rawUrl: null,
  text: null,
  markdown: {
    html: '<h2>Soins</h2>',
    body: '## Soins',
    base: 12,
    submitUrl: '/documents/fichiers/5/contenu',
    imagesUrl: '/documents/fichiers/5/images',
    modified: '30 décembre 2026 à 19h, par Michael',
    versions: [{ label: '12 novembre 2026 à 10h, par Malau', url: '/documents/fichiers/5/versions/3' }],
  },
  convertUrl: null,
  writing: false,
  facts: { type: 'Markdown · MD', folder: { label: 'Animaux', url: '/documents/dossiers/2' }, by: 'Michael', at: '12 novembre 2026 à 10h', entry: null, originalName: null },
  previous: null,
  following: null,
  path: [],
  tree: { nodes: [], rootCount: 0, trashCount: 0 },
  maxSize: 1000,
  canWrite: true,
  urls: { root: '/documents', trash: '/documents/corbeille', folders: '/documents/dossiers', upload: '/documents/fichiers', write: '/documents/fichiers/nouveau', move: '/documents/deplacer', throw: '/documents/jeter' },
}

describe('Un document Markdown', () => {
  it('se lit mis en forme, avec ses versions précédentes', () => {
    renderPage(Show, props)
    expect(screen.getByRole('heading', { name: 'Soins' })).toBeTruthy()
    expect(screen.getByRole('link', { name: /par Malau/ }).getAttribute('href')).toBe('/documents/fichiers/5/versions/3')
  })

  it('s’ouvre dans l’éditeur, et demande avant de perdre une saisie', async () => {
    renderPage(Show, props)
    fireEvent.click(screen.getByRole('button', { name: 'Modifier' }))
    const field = await screen.findByLabelText('Contenu')
    expect((field as HTMLTextAreaElement).value).toBe('## Soins')

    fireEvent.change(field, { target: { value: '## Soins du matin' } })
    fireEvent.click(screen.getByRole('button', { name: 'Annuler' }))
    expect(screen.getByText('Abandonner tes modifications ?')).toBeTruthy()
    expect(screen.getByLabelText('Contenu')).toBeTruthy()
  })

  it('s’ouvre dans l’éditeur dès sa création', async () => {
    renderPage(Show, { ...props, writing: true, markdown: { ...props.markdown!, body: '', html: '', modified: null, versions: [] } })
    expect(((await screen.findByLabelText('Contenu')) as HTMLTextAreaElement).value).toBe('')
  })

  it('se télécharge en Markdown, en PDF ou en OpenOffice', () => {
    renderPage(Show, props)
    fireEvent.click(screen.getByRole('button', { name: 'Télécharger' }))
    expect(screen.getAllByRole('menuitem').map((item) => [item.textContent, item.getAttribute('href')])).toEqual([
      ['Markdown (.md)', '/documents/fichiers/5/download'],
      ['PDF (.pdf)', '/documents/fichiers/5/telecharger/pdf'],
      ['OpenOffice (.odt)', '/documents/fichiers/5/telecharger/odt'],
    ])
  })

  it('ne se modifie pas en lecture seule', () => {
    renderPage(Show, { ...props, canWrite: false })
    expect(screen.queryByRole('button', { name: 'Modifier' })).toBeNull()
  })

  it('naît d’un document Word, si on peut écrire', () => {
    const word = { ...props, viewer: null, markdown: null }
    const { unmount } = renderPage(Show, { ...word, convertUrl: '/documents/fichiers/5/markdown' })
    expect(screen.getByRole('button', { name: 'Transformer en Markdown' })).toBeTruthy()
    unmount()
    renderPage(Show, word)
    expect(screen.queryByRole('button', { name: 'Transformer en Markdown' })).toBeNull()
  })
})
