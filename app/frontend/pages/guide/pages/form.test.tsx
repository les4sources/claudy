import { router } from '@inertiajs/react'
import { fireEvent, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import type { ChapterFormProps } from '../../../components/guide/ChapterForm'
import { suggestions } from '../../../components/guide/MarkdownEditor'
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

describe('Les liens proposés après [[', () => {
  it('cherche sans accents ni majuscules, et propose le titre pas encore écrit', () => {
    const pages = [{ title: 'Clés du gîte', section: 'Arriver' }]
    expect(suggestions('GITE', pages).map(({ title }) => title)).toEqual(['Clés du gîte', 'GITE'])
    expect(suggestions('cles du gite', pages)).toEqual(pages)
    expect(suggestions('', pages)).toEqual(pages)
  })
})
