// La barre d'outils de l'éditeur du Guide et des documents Markdown.
import type { ChainedCommands, Editor } from '@tiptap/core'
import type { ReactNode } from 'react'

import { Glyph } from '../guide_tables/Glyph'

type Tool = { title: string; face: ReactNode; run: (chain: ChainedCommands) => ChainedCommands; active?: (editor: Editor) => boolean }

const glyph = (d: string) => <Glyph d={d} size={16} />

const TEXT: Tool[] = [
  { title: 'Texte normal', face: '¶', run: (chain) => chain.setParagraph(), active: (editor) => editor.isActive('paragraph') },
  { title: 'Titre', face: <b>T1</b>, run: (chain) => chain.toggleHeading({ level: 2 }), active: (editor) => editor.isActive('heading', { level: 2 }) },
  { title: 'Sous-titre', face: <b>T2</b>, run: (chain) => chain.toggleHeading({ level: 3 }), active: (editor) => editor.isActive('heading', { level: 3 }) },
]
const MARKS: Tool[] = [
  { title: 'Gras (Ctrl+B)', face: <b>B</b>, run: (chain) => chain.toggleBold(), active: (editor) => editor.isActive('bold') },
  { title: 'Italique (Ctrl+I)', face: <i>I</i>, run: (chain) => chain.toggleItalic(), active: (editor) => editor.isActive('italic') },
  { title: 'Barré', face: <s>S</s>, run: (chain) => chain.toggleStrike(), active: (editor) => editor.isActive('strike') },
  { title: 'Code', face: glyph('m8 6-6 6 6 6M16 6l6 6-6 6'), run: (chain) => chain.toggleCode(), active: (editor) => editor.isActive('code') },
]
const BLOCKS: Tool[] = [
  { title: 'Liste à puces', face: glyph('M9 6h11M9 12h11M9 18h11M4 6h.01M4 12h.01M4 18h.01'), run: (chain) => chain.toggleBulletList(), active: (editor) => editor.isActive('bulletList') },
  { title: 'Liste numérotée', face: glyph('M10 6h10M10 12h10M10 18h10M4 4v4M3 8h2M3 14h2l-2 3h2'), run: (chain) => chain.toggleOrderedList(), active: (editor) => editor.isActive('orderedList') },
  { title: 'Liste de cases à cocher', face: glyph('M3 4h6v6H3zM4.5 7l1 1 2-2M13 7h8M13 17h8M3 14h6v6H3z'), run: (chain) => chain.toggleTaskList(), active: (editor) => editor.isActive('taskList') },
  { title: 'Encadré ou citation', face: glyph('M4 5v14M9 8h11M9 12h11M9 16h7'), run: (chain) => chain.toggleBlockquote(), active: (editor) => editor.isActive('blockquote') },
]
const INSERTS: Tool[] = [
  { title: 'Tableau', face: glyph('M3 4h18v16H3zM3 10h18M3 15h18M10 4v16'), run: (chain) => chain.insertTable({ rows: 3, cols: 3, withHeaderRow: true }) },
  { title: 'Séparateur', face: glyph('M4 12h16'), run: (chain) => chain.setHorizontalRule() },
]
const HISTORY: Tool[] = [
  { title: 'Annuler (Ctrl+Z)', face: glyph('M9 14 4 9l5-5M4 9h10.5a5.5 5.5 0 0 1 0 11H11'), run: (chain) => chain.undo() },
  { title: 'Rétablir (Ctrl+Maj+Z)', face: glyph('m15 14 5-5-5-5M20 9H9.5a5.5 5.5 0 0 0 0 11H13'), run: (chain) => chain.redo() },
]
// Seulement quand le curseur est dans un tableau.
const TABLE: Tool[] = [
  { title: 'Ajouter une ligne', face: '+ ligne', run: (chain) => chain.addRowAfter() },
  { title: 'Ajouter une colonne', face: '+ colonne', run: (chain) => chain.addColumnAfter() },
  { title: 'Supprimer la ligne', face: '− ligne', run: (chain) => chain.deleteRow() },
  { title: 'Supprimer la colonne', face: '− colonne', run: (chain) => chain.deleteColumn() },
  { title: 'Supprimer le tableau', face: 'Supprimer le tableau', run: (chain) => chain.deleteTable() },
]

export function EditorToolbar({ editor, raw, onToggleRaw, onLink, onImage, onGuideLink }: { editor: Editor; raw: boolean; onToggleRaw: () => void; onLink: () => void; onImage?: () => void; onGuideLink?: () => void }) {
  const group = (label: string, tools: Tool[]) => (
    <div className="ui-ed-g" role="group" aria-label={label}>
      {tools.map((tool) => (
        <ToolButton key={tool.title} title={tool.title} pressed={tool.active?.(editor)} onClick={() => tool.run(editor.chain().focus()).run()}>
          {tool.face}
        </ToolButton>
      ))}
    </div>
  )

  return (
    <div className="ui-ed-t" role="toolbar" aria-label="Mise en forme">
      {!raw && (
        <>
          {group('Paragraphe', TEXT)}
          {group('Caractères', MARKS)}
          {group('Listes', BLOCKS)}
          <div className="ui-ed-g" role="group" aria-label="Insérer">
            <ToolButton title="Lien vers une adresse" pressed={editor.isActive('link')} onClick={onLink}>
              {glyph('M10 13a5 5 0 0 0 7.5.5l3-3a5 5 0 0 0-7-7l-1.7 1.7M14 11a5 5 0 0 0-7.5-.5l-3 3a5 5 0 0 0 7 7l1.7-1.7')}
            </ToolButton>
            {onGuideLink && (
              <ToolButton title="Lien vers un chapitre du Guide (ou tape [[)" onClick={onGuideLink}>
                {glyph('M2 4h6a4 4 0 0 1 4 4v13a3 3 0 0 0-3-3H2ZM22 4h-6a4 4 0 0 0-4 4v13a3 3 0 0 1 3-3h7Z')}
              </ToolButton>
            )}
            {onImage && (
              <ToolButton title="Image (ou glisse-la, ou colle-la)" onClick={onImage}>
                {glyph('M3 3h18v18H3zM9 7a2 2 0 1 0 0 4 2 2 0 0 0 0-4M21 15l-3.1-3.1a2 2 0 0 0-2.8 0L6 21')}
              </ToolButton>
            )}
          </div>
          {group('Blocs', INSERTS)}
          {group('Historique', HISTORY)}
          {editor.isActive('table') && group('Tableau', TABLE)}
        </>
      )}
      <ToolButton title="Voir et modifier le Markdown" pressed={raw} onClick={onToggleRaw} last>
        Markdown
      </ToolButton>
    </div>
  )
}

function ToolButton({ title, pressed, last, onClick, children }: { title: string; pressed?: boolean; last?: boolean; onClick: () => void; children: ReactNode }) {
  return (
    <button type="button" className={last ? 'is-last' : undefined} title={title} aria-label={title} aria-pressed={pressed} onMouseDown={(event) => event.preventDefault()} onClick={onClick}>
      {children}
    </button>
  )
}
