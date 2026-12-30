import { router } from '@inertiajs/react'
import type { Editor } from '@tiptap/core'
import { act, fireEvent, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import type { ChapterFormProps } from '../../../components/guide/ChapterForm'
import { suggestions } from '../../../components/guide/MarkdownEditor'
import { completeAddress } from '../../../components/guide/WritingTools'
import { renderPage } from '../../../test/render_page'
import Edit from './edit'

// Un Markdown que l'éditeur écrirait autrement (`*` au lieu de `-`).
const BODY = '* Le ticket\n* La photo\n\nVoir [[Payer une facture]].'

const props: ChapterFormProps = {
  chapter: { title: 'Soumettre une note de frais', guideChapterId: '1', body: BODY },
  sections: [{ value: '1', label: 'Procédures' }],
  linkable: [{ title: 'Payer une facture', section: 'Procédures' }],
  persisted: true,
  urls: { root: '/guide', section: '/guide/chapters/1', back: '/guide/pages/1', submit: '/guide/pages/1', upload: '/up' },
}

const save = () => fireEvent.click(screen.getByRole('button', { name: 'Enregistrer' }))
const sent = (patch: { mock: { calls: unknown[][] } }) => patch.mock.calls[0][1]

afterEach(() => vi.restoreAllMocks())

describe('Modifier un chapitre du Guide', () => {
  it('ouvrir puis enregistrer sans toucher au texte le renvoie tel quel', async () => {
    const patch = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(Edit, props)
    await screen.findByRole('textbox', { name: 'Contenu' })
    save()

    expect(sent(patch)).toEqual({ guide_page: { title: props.chapter.title, guide_chapter_id: '1', body: BODY, summary: '' } })
  })

  it('le Markdown tapé à la main est ce qui part, même revenu à l’éditeur visuel', async () => {
    const patch = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(Edit, props)
    const markdown = await screen.findByRole('button', { name: 'Voir et modifier le Markdown' })
    fireEvent.click(markdown)
    fireEvent.change(screen.getByRole('textbox', { name: 'Contenu, en Markdown' }), { target: { value: '* Un seul point' } })
    fireEvent.click(markdown)
    expect(screen.getByRole('textbox', { name: 'Contenu' }).textContent).toBe('Un seul point')
    save()

    expect(sent(patch)).toMatchObject({ guide_page: { body: '* Un seul point' } })
  })

  it('refuse un titre vide', () => {
    const patch = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(Edit, props)
    fireEvent.change(screen.getByRole('textbox', { name: 'Titre' }), { target: { value: ' ' } })
    save()

    expect(patch).not.toHaveBeenCalled()
    expect(screen.getAllByText('Donne un titre au chapitre.').length).toBeGreaterThan(0)
  })
})

describe('Les outils de l’éditeur', () => {
  const open = async (body: string) => {
    const patch = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(Edit, { ...props, chapter: { ...props.chapter, body } })
    const field = await screen.findByRole('textbox', { name: 'Contenu' })
    fireEvent.focus(field)
    return { patch, field, editor: (field as HTMLElement & { editor: Editor }).editor }
  }

  it('ne viennent que sur du texte sélectionné', async () => {
    const { patch, editor } = await open('Bonjour')
    expect(screen.queryByRole('toolbar')).toBeNull()

    act(() => void editor.commands.selectAll())
    fireEvent.click(screen.getByRole('button', { name: 'Gras (Ctrl+B)' }))
    save()
    expect(sent(patch)).toMatchObject({ guide_page: { body: '**Bonjour**' } })
  })

  it('posent un lien avec Ctrl+K, sans ouvrir la palette', async () => {
    const { patch, field, editor } = await open('Bonjour')
    const palette = vi.fn()
    window.addEventListener('keydown', palette)
    act(() => void editor.commands.selectAll())
    fireEvent.keyDown(field, { key: 'k', ctrlKey: true })
    window.removeEventListener('keydown', palette)
    expect(palette).not.toHaveBeenCalled()

    const address = screen.getByRole('textbox', { name: 'Adresse du lien' })
    fireEvent.change(address, { target: { value: 'les4sources.be' } })
    fireEvent.keyDown(address, { key: 'Enter' })
    save()
    expect(sent(patch)).toMatchObject({ guide_page: { body: '[Bonjour](https://les4sources.be)' } })
  })

  it('proposent d’insérer sur une ligne vide', async () => {
    const { editor } = await open('')
    act(() => void editor.commands.focus())
    fireEvent.click(screen.getByRole('button', { name: 'Insérer' }))
    fireEvent.click(screen.getByRole('button', { name: 'Tableau' }))
    expect(editor.isActive('table')).toBe(true)
  })

  it('complètent une adresse tapée sans https', () => {
    expect(completeAddress('les4sources.be/pain')).toBe('https://les4sources.be/pain')
    expect(completeAddress('/guide')).toBe('/guide')
    expect(completeAddress('info@exemple.be')).toBe('mailto:info@exemple.be')
  })
})

describe('Les liens proposés après [[', () => {
  it('cherche sans accents ni majuscules, et propose le titre pas encore écrit', () => {
    const pages = [{ title: 'Clés du gîte', section: 'Arriver' }]
    expect(suggestions('GITE', pages).map(({ title }) => title)).toEqual(['Clés du gîte', 'GITE'])
    expect(suggestions('cles du gite', pages)).toEqual(pages)
    expect(suggestions('', pages)).toEqual(pages)
  })
})
