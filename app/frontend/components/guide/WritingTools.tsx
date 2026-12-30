// Les outils de l'éditeur, qui ne se montrent qu'au moment utile (Michael,
// 2026-12-30, « aussi bien fait que sur Medium ») :
// - du texte sélectionné, ou le curseur dans un lien : la bulle, au-dessus ;
// - une ligne vide : le « + » dans la marge, qui déplie ce qu'on peut insérer ;
// - le curseur dans un tableau : ses lignes et ses colonnes.
// Tout se place par rapport à `frame`, le cadre (position: relative) du texte.
import type { ChainedCommands, Editor } from '@tiptap/core'
import type { Level } from '@tiptap/extension-heading'
import { useEffect, useLayoutEffect, useRef, useState, type ReactNode, type RefObject } from 'react'

import { insertVideo } from '../../utils/youtube'
import { Glyph } from '../guide_tables/Glyph'

type Tool = { title: string; face: ReactNode; run: (chain: ChainedCommands) => ChainedCommands; active?: (editor: Editor) => boolean }
type Props = {
  editor: Editor
  frame: RefObject<HTMLElement | null>
  // Le curseur ou le focus est dans l'éditeur.
  active: boolean
  // Les deux niveaux de titre proposés.
  levels: [Level, Level]
  // L'adresse en cours de saisie ; `null` : on ne pose pas de lien.
  address: string | null
  onAddress: (address: string | null) => void
  onImage?: () => void
  onGuideLink?: () => void
}

const glyph = (d: string) => <Glyph d={d} size={18} />
const LINK = 'M10 13a5 5 0 0 0 7.5.5l3-3a5 5 0 0 0-7-7l-1.7 1.7M14 11a5 5 0 0 0-7.5-.5l-3 3a5 5 0 0 0 7 7l1.7-1.7'
const GAP = 10

const MARKS: Tool[] = [
  { title: 'Gras (Ctrl+B)', face: <b>B</b>, run: (chain) => chain.toggleBold(), active: (editor) => editor.isActive('bold') },
  { title: 'Italique (Ctrl+I)', face: <i>i</i>, run: (chain) => chain.toggleItalic(), active: (editor) => editor.isActive('italic') },
  { title: 'Barré', face: <s>S</s>, run: (chain) => chain.toggleStrike(), active: (editor) => editor.isActive('strike') },
]
const QUOTE: Tool = { title: 'Encadré ou citation', face: glyph('M4 5v14M9 8h11M9 12h11M9 16h7'), run: (chain) => chain.toggleBlockquote(), active: (editor) => editor.isActive('blockquote') }
const BULLETS: Tool = { title: 'Liste à puces', face: glyph('M9 6h11M9 12h11M9 18h11M4 6h.01M4 12h.01M4 18h.01'), run: (chain) => chain.toggleBulletList(), active: (editor) => editor.isActive('bulletList') }
const INSERTS: Tool[] = [
  BULLETS,
  { title: 'Liste numérotée', face: glyph('M10 6h10M10 12h10M10 18h10M4 4v4M3 8h2M3 14h2l-2 3h2'), run: (chain) => chain.toggleOrderedList() },
  { title: 'Liste de cases à cocher', face: glyph('M3 4h6v6H3zM4.5 7l1 1 2-2M13 7h8M13 17h8M3 14h6v6H3z'), run: (chain) => chain.toggleTaskList() },
  QUOTE,
  { title: 'Tableau', face: glyph('M3 4h18v16H3zM3 10h18M3 15h18M10 4v16'), run: (chain) => chain.insertTable({ rows: 3, cols: 3, withHeaderRow: true }) },
  { title: 'Séparateur', face: glyph('M4 12h2M11 12h2M18 12h2'), run: (chain) => chain.setHorizontalRule() },
]
const TABLE: Tool[] = [
  { title: 'Ajouter une ligne', face: '+ ligne', run: (chain) => chain.addRowAfter() },
  { title: 'Ajouter une colonne', face: '+ colonne', run: (chain) => chain.addColumnAfter() },
  { title: 'Supprimer la ligne', face: '− ligne', run: (chain) => chain.deleteRow() },
  { title: 'Supprimer la colonne', face: '− colonne', run: (chain) => chain.deleteColumn() },
  { title: 'Supprimer le tableau', face: 'Supprimer', run: (chain) => chain.deleteTable() },
]

export function WritingTools({ editor, frame, active, levels, address, onAddress, onImage, onGuideLink }: Props) {
  const bubble = useRef<HTMLDivElement>(null)
  const plus = useRef<HTMLDivElement>(null)
  const table = useRef<HTMLDivElement>(null)
  // La position de la ligne vide dont le « + » est déplié.
  const [adding, setAdding] = useState<number | null>(null)
  // L'adresse de la vidéo à insérer sur cette ligne ; `null` : on ne la demande pas.
  const [video, setVideo] = useState<{ address: string; refused?: boolean } | null>(null)
  // La bulle attend que la souris ait fini de sélectionner.
  const [pressing, setPressing] = useState(false)

  useEffect(() => {
    const dom = editor.view.dom
    const down = () => setPressing(true)
    const up = () => setPressing(false)
    dom.addEventListener('mousedown', down)
    window.addEventListener('mouseup', up)
    return () => {
      dom.removeEventListener('mousedown', down)
      window.removeEventListener('mouseup', up)
    }
  }, [editor])

  const { selection, doc } = editor.state
  const { from, to, empty, $from } = selection
  const node = 'node' in selection
  const selected = !empty && !node && !editor.isActive('codeBlock') && doc.textBetween(from, to, ' ').trim() !== ''
  const inLink = empty && editor.isActive('link')
  const linking = address !== null
  const showBubble = active && !pressing && (selected || inLink || linking)
  const blank = empty && $from.depth === 1 && $from.parent.type.name === 'paragraph' && $from.parent.content.size === 0
  const showPlus = active && blank && !linking
  const open = showPlus && adding === from
  const showTable = active && !showBubble && editor.isActive('table')

  // Après chaque rendu : le texte a pu bouger sous les outils.
  useLayoutEffect(() => {
    const box = frame.current?.getBoundingClientRect()
    if (!box) return
    try {
      if (bubble.current) {
        const start = editor.view.coordsAtPos(from)
        const end = editor.view.coordsAtPos(to)
        const { offsetWidth: width, offsetHeight: height } = bubble.current
        // Sur plusieurs lignes, la bulle se centre sur la colonne de texte.
        const middle = Math.abs(start.top - end.top) < 4 ? (start.left + end.right) / 2 : box.left + box.width / 2
        const left = Math.max(0, Math.min(middle - box.left - width / 2, box.width - width))
        const below = start.top - height - GAP < 8
        bubble.current.style.left = `${left}px`
        bubble.current.style.top = `${below ? end.bottom - box.top + GAP : start.top - box.top - height - GAP}px`
        bubble.current.style.setProperty('--tip', `${Math.max(16, Math.min(middle - box.left - left, width - 16))}px`)
        bubble.current.classList.toggle('is-below', below)
      }
      if (plus.current) {
        const line = editor.view.coordsAtPos(from)
        plus.current.style.top = `${(line.top + line.bottom) / 2 - box.top - plus.current.offsetHeight / 2}px`
      }
      if (table.current) {
        const at = editor.view.domAtPos(from).node
        const grid = (at instanceof Element ? at : at.parentElement)?.closest('table')?.getBoundingClientRect()
        if (grid) {
          table.current.style.left = `${Math.max(0, grid.left - box.left)}px`
          table.current.style.top = `${grid.top - box.top - table.current.offsetHeight - 6}px`
        }
      }
    } catch {
      // La position n'est pas encore dessinée : le prochain rendu la retrouvera.
    }
  })

  const saveVideo = () => {
    if (!insertVideo(editor, video?.address ?? '')) return setVideo((current) => current && { ...current, refused: true })
    setVideo(null)
    setAdding(null)
  }
  const closeRail = () => {
    setVideo(null)
    setAdding(null)
    editor.commands.focus()
  }

  const run = (tool: Tool) => {
    setAdding(null)
    tool.run(editor.chain().focus()).run()
  }
  const button = (tool: Tool) => (
    <ToolButton key={tool.title} title={tool.title} pressed={tool.active?.(editor)} onClick={() => run(tool)}>
      {tool.face}
    </ToolButton>
  )
  const heading = (level: Level, title: string, face: ReactNode): Tool => ({
    title,
    face,
    run: (chain) => chain.toggleHeading({ level }),
    active: (current) => current.isActive('heading', { level }),
  })
  const titles = [heading(levels[0], 'Titre', <b className="is-big">T</b>), heading(levels[1], 'Sous-titre', <b className="is-small">T</b>)]
  const href = (editor.getAttributes('link').href as string | undefined) ?? ''

  const saveLink = () => {
    const chain = editor.chain().focus().extendMarkRange('link')
    const target = completeAddress(address ?? '')
    if (target) chain.setLink({ href: target }).run()
    else chain.unsetLink().run()
    onAddress(null)
  }
  const cancelLink = () => {
    onAddress(null)
    editor.commands.focus()
  }

  return (
    <>
      {showBubble && (
        <div ref={bubble} className="ui-wr-bubble" role="toolbar" aria-label="Mise en forme">
          {linking ? (
            <>
              <input
                type="url"
                aria-label="Adresse du lien"
                placeholder="Colle ou tape une adresse…"
                autoComplete="off"
                autoFocus
                value={address}
                onChange={(event) => onAddress(event.target.value)}
                // Le champ vit dans le formulaire : Entrée ne doit pas l'envoyer.
                onKeyDown={(event) => {
                  if (event.key !== 'Enter' && event.key !== 'Escape') return
                  event.preventDefault()
                  event.stopPropagation()
                  if (event.key === 'Enter') saveLink()
                  else cancelLink()
                }}
              />
              <ToolButton title="Poser le lien" onClick={saveLink}>
                {glyph('m5 12 5 5L20 7')}
              </ToolButton>
              <ToolButton title="Annuler" onClick={cancelLink}>
                {glyph('M6 6l12 12M18 6 6 18')}
              </ToolButton>
            </>
          ) : inLink ? (
            <>
              <a href={href} target="_blank" rel="noreferrer">
                {href}
              </a>
              <ToolButton title="Changer l’adresse" onClick={() => onAddress(href)}>
                {glyph('M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4Z')}
              </ToolButton>
              <ToolButton title="Retirer le lien" onClick={() => editor.chain().focus().extendMarkRange('link').unsetLink().run()}>
                {glyph('M6 6l12 12M18 6 6 18')}
              </ToolButton>
            </>
          ) : (
            <>
              {MARKS.map(button)}
              <ToolButton title="Lien (Ctrl+K)" pressed={editor.isActive('link')} onClick={() => onAddress(href)}>
                {glyph(LINK)}
              </ToolButton>
              <span className="ui-wr-sep" />
              {[...titles, QUOTE, BULLETS].map(button)}
            </>
          )}
        </div>
      )}
      {showPlus && (
        <div ref={plus} className={`ui-wr-plus${open ? ' is-open' : ''}`} onKeyDown={(event) => event.key === 'Escape' && (event.stopPropagation(), closeRail())}>
          <ToolButton title={open ? 'Refermer' : 'Insérer'} expanded={open} onClick={() => (open ? closeRail() : (setVideo(null), setAdding(from)))}>
            {glyph('M12 5v14M5 12h14')}
          </ToolButton>
          {open && video && (
            <div className="ui-wr-rail ui-wr-video">
              <input
                type="url"
                aria-label="Adresse de la vidéo YouTube"
                aria-invalid={video.refused}
                placeholder="Colle l’adresse d’une vidéo YouTube…"
                autoComplete="off"
                autoFocus
                value={video.address}
                onChange={(event) => setVideo({ address: event.target.value })}
                onKeyDown={(event) => {
                  if (event.key !== 'Enter') return
                  event.preventDefault()
                  event.stopPropagation()
                  saveVideo()
                }}
              />
              <ToolButton title="Ajouter la vidéo" onClick={saveVideo}>
                {glyph('m5 12 5 5L20 7')}
              </ToolButton>
              {video.refused && (
                <span className="ui-error" role="alert">
                  Ce n’est pas l’adresse d’une vidéo YouTube.
                </span>
              )}
            </div>
          )}
          {open && !video && (
            <div className="ui-wr-rail" role="toolbar" aria-label="Insérer">
              {titles.map(button)}
              {onImage && (
                <ToolButton title="Image" onClick={() => (setAdding(null), onImage())}>
                  {glyph('M3 3h18v18H3zM9 7a2 2 0 1 0 0 4 2 2 0 0 0 0-4M21 15l-3.1-3.1a2 2 0 0 0-2.8 0L6 21')}
                </ToolButton>
              )}
              <ToolButton title="Vidéo YouTube" onClick={() => setVideo({ address: '' })}>
                {glyph('M5 5h14a3 3 0 0 1 3 3v8a3 3 0 0 1-3 3H5a3 3 0 0 1-3-3V8a3 3 0 0 1 3-3ZM10 9l5 3-5 3Z')}
              </ToolButton>
              {INSERTS.map(button)}
              {onGuideLink && (
                <ToolButton title="Lien vers un chapitre du Guide" onClick={() => (setAdding(null), onGuideLink())}>
                  {glyph('M2 4h6a4 4 0 0 1 4 4v13a3 3 0 0 0-3-3H2ZM22 4h-6a4 4 0 0 0-4 4v13a3 3 0 0 1 3-3h7Z')}
                </ToolButton>
              )}
            </div>
          )}
        </div>
      )}
      {showTable && (
        <div ref={table} className="ui-wr-table" role="toolbar" aria-label="Tableau">
          {TABLE.map(button)}
        </div>
      )}
    </>
  )
}

// « les4sources.be » suffit : on ajoute https://. Une adresse interne (/guide),
// une ancre ou un mailto: restent tels quels.
export function completeAddress(typed: string): string {
  const address = typed.trim()
  if (/^[^\s@/]+@[^\s@/]+\.[a-z]{2,}$/i.test(address)) return `mailto:${address}`
  return !address || /^([a-z][a-z+.-]*:|\/|#)/i.test(address) ? address : `https://${address}`
}

function ToolButton({ title, pressed, expanded, onClick, children }: { title: string; pressed?: boolean; expanded?: boolean; onClick: () => void; children: ReactNode }) {
  return (
    // `mousedown` retenu : le texte garde sa sélection.
    <button type="button" title={title} aria-label={title} aria-pressed={pressed} aria-expanded={expanded} onMouseDown={(event) => event.preventDefault()} onClick={onClick}>
      {children}
    </button>
  )
}
