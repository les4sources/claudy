// L'éditeur du Guide (Tiptap) avec les mêmes extensions que
// `MarkdownEditor`. Garde-fou du 2026-12-17 : depuis la mise à
// jour de Tiptap du 2026-10-26, yarn installait DEUX `prosemirror-model`
// (1.25.7 et 1.25.12). Entrée ne passait plus à la ligne, « - » ne faisait
// plus de liste (« Can not convert <> to a Fragment (looks like multiple
// versions of prosemirror-model were loaded) »). Ces commandes lèvent cette
// erreur dès qu'une seconde copie revient dans node_modules.
import { Editor } from '@tiptap/core'
import StarterKit from '@tiptap/starter-kit'
import Image from '@tiptap/extension-image'
import { TableKit } from '@tiptap/extension-table'
import { TaskList, TaskItem } from '@tiptap/extension-list'
import { Markdown } from '@tiptap/markdown'
import { afterEach, describe, expect, it } from 'vitest'
import { GuideLink } from './guide_link'
import { insertVideo, YoutubeVideo, youtubeId } from './youtube'

let editor: Editor | null = null

const buildEditor = (markdown: string) => {
  editor = new Editor({
    element: document.createElement('div'),
    extensions: [
      StarterKit.configure({ heading: { levels: [2, 3, 4] }, underline: false }),
      Image,
      TableKit.configure({ table: { resizable: false } }),
      TaskList,
      TaskItem.configure({ nested: true }),
      GuideLink,
      YoutubeVideo,
      Markdown,
    ],
    content: markdown,
    contentType: 'markdown',
  })
  return editor
}

afterEach(() => {
  editor?.destroy()
  editor = null
})

describe("l'éditeur du Guide", () => {
  it('passe à la ligne (Entrée = nouveau paragraphe)', () => {
    const ed = buildEditor('Ligne un')
    ed.commands.setTextSelection(ed.state.doc.content.size - 1)

    expect(ed.commands.splitBlock()).toBe(true)
    ed.commands.insertContent('Ligne deux')

    expect(ed.getMarkdown().trim()).toBe('Ligne un\n\nLigne deux')
  })

  it('fait des listes à puces et numérotées', () => {
    const ed = buildEditor('Un point')

    expect(ed.commands.toggleBulletList()).toBe(true)
    expect(ed.getMarkdown().trim()).toBe('- Un point')

    expect(ed.commands.toggleOrderedList()).toBe(true)
    expect(ed.getMarkdown().trim()).toBe('1. Un point')
  })

  it('garde les liens [[Titre]] vers les autres chapitres', () => {
    const ed = buildEditor('Voir [[Note de frais]].')

    expect(ed.getMarkdown().trim()).toBe('Voir [[Note de frais]].')
  })
})

describe('vidéos YouTube', () => {
  const address = 'https://www.youtube.com/watch?v=dQw4w9WgXcQ'

  it('reconnaît les adresses d’une vidéo, et rien d’autre', () => {
    for (const url of [address, 'https://youtu.be/dQw4w9WgXcQ?si=abc', 'https://m.youtube.com/watch?list=x&v=dQw4w9WgXcQ', 'https://youtube.com/shorts/dQw4w9WgXcQ'])
      expect(youtubeId(url)).toBe('dQw4w9WgXcQ')
    for (const url of ['https://www.youtube.com/@4sources', 'https://vimeo.com/123', 'dQw4w9WgXcQ', '']) expect(youtubeId(url)).toBeNull()
  })

  it('lit et réécrit l’adresse telle quelle', () => {
    const source = `Avant.\n\n${address}\n\nAprès.`
    const editor = buildEditor(source)
    expect(editor.getJSON().content?.map((node) => node.type)).toEqual(['paragraph', 'youtubeVideo', 'paragraph'])
    expect(editor.getMarkdown().trim()).toBe(source)
  })

  it('laisse un lien dans une phrase ou dans une liste', () => {
    const editor = buildEditor(`Regarde ${address} vite.\n\n- ${address}\n- autre`)
    expect(JSON.stringify(editor.getJSON())).not.toContain('youtubeVideo')
    expect(editor.getText()).toContain(address)
    // Une liste aérée se lit en paragraphes : même règle.
    editor.commands.setContent(`- ${address}\n\n- autre`, { contentType: 'markdown' })
    expect(JSON.stringify(editor.getJSON())).not.toContain('youtubeVideo')
  })

  it('remplace la ligne vide par la vidéo et continue dessous', () => {
    const editor = buildEditor('Avant.')
    editor.chain().setTextSelection(7).splitBlock().run()
    expect(insertVideo(editor, 'https://vimeo.com/123')).toBe(false)
    expect(insertVideo(editor, ` ${address} `)).toBe(true)
    editor.commands.insertContent('Après.')
    expect(editor.getMarkdown().trim()).toBe(`Avant.\n\n${address}\n\nAprès.`)
  })
})
