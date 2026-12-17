// L'éditeur du Guide (Tiptap) avec les mêmes extensions que
// `guide_editor_controller.js`. Garde-fou du 2026-12-17 : depuis la mise à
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
// @ts-expect-error contrôleur Stimulus en JS, sans déclaration de types
import { GuideLink } from './guide_link'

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
