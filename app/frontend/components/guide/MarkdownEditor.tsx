// L'éditeur visuel du Guide (Tiptap, 2026-10-19). Ce qu'il écrit est du
// MARKDOWN : la chaîne donnée à `onChange` est ce qui est enregistré, et c'est
// elle qu'on édite telle quelle en mode « Markdown ».
//
// Les images partent tout de suite (`uploadImage`) et s'insèrent par l'adresse
// reçue. `[[` ouvre la liste des chapitres du Guide.
//
// La page est nue : les outils (`WritingTools`) viennent quand on sélectionne du
// texte ou qu'on s'arrête sur une ligne vide. Ctrl+S enregistre le formulaire.
//
// `onChange` n'est appelé qu'après une vraie modification : ouvrir un chapitre
// et l'enregistrer sans y toucher ne crée pas de version fantôme, même si
// l'éditeur aurait normalisé le Markdown autrement.
import { Editor } from '@tiptap/core'
import type { Level } from '@tiptap/extension-heading'
import Image from '@tiptap/extension-image'
import { TaskItem, TaskList } from '@tiptap/extension-list'
import Placeholder from '@tiptap/extension-placeholder'
import { TableKit } from '@tiptap/extension-table'
import { Selection } from '@tiptap/extensions'
import { Markdown } from '@tiptap/markdown'
import { NodeSelection, TextSelection } from '@tiptap/pm/state'
import StarterKit from '@tiptap/starter-kit'
import { useEffect, useReducer, useRef, useState } from 'react'

import { GuideLink, normalizeTitle } from '../../utils/guide_link'
import { insertVideo, YoutubeVideo } from '../../utils/youtube'
import { WritingTools } from './WritingTools'

export type Linkable = { title: string; section: string }
type LinkMenu = { items: Linkable[]; from: number; to: number; left: number; top?: number; bottom?: number }

// `linkable` est propre au Guide : sans lui (un document Markdown), pas de liens
// `[[…]]`. Sans `uploadImage`, pas d'images.
// `levels` : les titres que le texte peut porter ; les autres seraient perdus.
type Props = {
  label: string
  initial: string
  onChange: (markdown: string) => void
  linkable?: Linkable[]
  // Range l'image et rend l'adresse à écrire dans le texte.
  uploadImage?: (image: File) => Promise<string>
  levels?: Level[]
  // Le curseur attend déjà dans le texte.
  autoFocus?: boolean
}

export function MarkdownEditor({ label, initial, onChange, linkable, uploadImage, levels = [2, 3, 4], autoFocus = false }: Props) {
  const frame = useRef<HTMLDivElement>(null)
  const host = useRef<HTMLDivElement>(null)
  const source = useRef<HTMLTextAreaElement>(null)
  const file = useRef<HTMLInputElement>(null)
  const [editor, setEditor] = useState<Editor | null>(null)
  const [markdown, setMarkdown] = useState(initial)
  const [raw, setRaw] = useState(false)
  const [status, setStatus] = useState<{ text: string; failed?: boolean } | null>(null)
  const [dragging, setDragging] = useState(false)
  const [address, setAddress] = useState<string | null>(null)
  const [active, setActive] = useState(false)
  const [menu, setMenu] = useState<LinkMenu | null>(null)
  const [choice, setChoice] = useState(0)
  // Les outils suivent le curseur : chaque transaction les redessine.
  const [, refresh] = useReducer((count: number) => count + 1, 0)

  const write = (text: string) => {
    setMarkdown(text)
    onChange(text)
  }

  const chooseLink = (item: Linkable | undefined) => {
    if (!item || !menu || !editor) return
    setMenu(null)
    editor
      .chain()
      .focus()
      .insertContentAt({ from: menu.from, to: menu.to }, [
        { type: 'guideLink', attrs: { title: item.title } },
        { type: 'text', text: ' ' },
      ])
      .run()
  }

  // `true` : il y avait des images, l'éditeur n'a rien d'autre à faire du
  // collage ou du dépôt.
  const takeImages = (files: FileList | null | undefined) => {
    const images = Array.from(files ?? []).filter((item) => item.type.startsWith('image/'))
    if (images.length > 0 && !uploadImage) setStatus({ text: 'Les images ne s’ajoutent pas dans ce document.', failed: true })
    else images.forEach(upload)
    return images.length > 0
  }

  // Une adresse YouTube collée sur une ligne vide devient la vidéo ; ailleurs,
  // elle reste un lien.
  const takeVideo = (text: string | undefined) => {
    const selection = editor?.state.selection
    return Boolean(editor && text && selection?.empty && selection.$from.parent.content.size === 0 && insertVideo(editor, text))
  }

  const upload = (image: File) => {
    setStatus({ text: `Envoi de « ${image.name} »…` })
    uploadImage?.(image).then(
      (src) => {
        live.current.insertImage(src, image.name.replace(/\.[^.]+$/, '').replace(/[-_]+/g, ' '))
        setStatus({ text: `Image « ${image.name} » ajoutée.` })
      },
      (error: Error) => setStatus({ text: error.message || `L’image « ${image.name} » n’a pas pu être envoyée.`, failed: true }),
    )
  }

  const insertImage = (src: string, alt: string) => {
    if (!raw) {
      if (!editor) return
      const { selection } = editor.state
      const { $from, to, empty } = selection
      // Une image déjà choisie n'est pas remplacée : la suivante vient après.
      // Au début d'un paragraphe écrit, elle se pose au-dessus sans le couper.
      const at = selection instanceof NodeSelection ? to : empty && $from.parentOffset === 0 && $from.parent.content.size > 0 ? $from.before() : { from: $from.pos, to }
      editor.chain().focus().insertContentAt(at, { type: 'image', attrs: { src, alt } }).run()
      // Le curseur passe à la ligne d'après, prêt pour la suite du texte.
      const { state, view } = editor
      const after = state.selection instanceof NodeSelection ? state.selection.to : state.selection.from
      view.dispatch(state.tr.setSelection(TextSelection.near(state.doc.resolve(after))).scrollIntoView())
      return
    }
    const field = source.current
    const at = field?.selectionStart ?? markdown.length
    write(`${markdown.slice(0, at)}\n![${alt}](${src})\n${markdown.slice(at)}`)
  }

  // Flèches, Entrée ou Tab pour choisir, Échap pour garder `[[` tel quel.
  const dismissed = useRef<number | null>(null)
  const keys = (event: KeyboardEvent) => {
    if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 'k' && editor && (!editor.state.selection.empty || editor.isActive('link'))) {
      event.preventDefault()
      // Ailleurs, Ctrl+K ouvre la palette.
      event.stopPropagation()
      setAddress((editor.getAttributes('link').href as string | undefined) ?? '')
      return true
    }
    if (!menu) return false
    if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
      setChoice((choice + (event.key === 'ArrowDown' ? 1 : menu.items.length - 1)) % menu.items.length)
      return true
    }
    if (event.key === 'Enter' || event.key === 'Tab') {
      chooseLink(menu.items[choice])
      return true
    }
    if (event.key === 'Escape') {
      dismissed.current = menu.from
      setMenu(null)
      return true
    }
    return false
  }

  // La liste des chapitres, sous le curseur, tant que le texte qui le précède
  // est un `[[` pas encore refermé.
  const lookForLink = (current: Editor) => {
    if (!linkable) return
    const { $from, empty } = current.state.selection
    const before = empty ? $from.parent.textBetween(Math.max(0, $from.parentOffset - 80), $from.parentOffset, null, '\ufffc') : ''
    const typed = /\[\[([^[\]|\n\ufffc]{0,60})$/.exec(before)
    const from = typed ? $from.pos - typed[0].length : null
    if (!typed || from === null || from === dismissed.current) return setMenu(null)
    const items = suggestions(typed[1], linkable)
    if (items.length === 0) return setMenu(null)
    const { left, top, bottom } = current.view.coordsAtPos($from.pos)
    const below = bottom + 6 + items.length * MENU_ROW < window.innerHeight
    setChoice((index) => Math.min(index, items.length - 1))
    setMenu({ items, from, to: $from.pos, left: Math.max(8, Math.min(left, window.innerWidth - 336)), ...(below ? { top: bottom + 6 } : { bottom: window.innerHeight - top + 6 }) })
  }

  // L'éditeur est monté une fois ; ses rappels lisent toujours les gestes du
  // dernier rendu.
  const live = useRef({ write, takeImages, takeVideo, insertImage, keys, lookForLink })
  live.current = { write, takeImages, takeVideo, insertImage, keys, lookForLink }

  useEffect(() => {
    const created = new Editor({
      element: host.current!,
      extensions: [
        StarterKit.configure({
          heading: { levels },
          // Le soulignement n'existe pas en Markdown : il serait perdu.
          underline: false,
          link: { openOnClick: false, autolink: true, defaultProtocol: 'https' },
        }),
        Placeholder.configure({ placeholder: 'Écris ici…' }),
        Image.configure({ inline: false, allowBase64: false }),
        TableKit.configure({ table: { resizable: false } }),
        TaskList,
        TaskItem.configure({ nested: true }),
        // La sélection reste visible pendant qu'on tape l'adresse d'un lien.
        Selection,
        YoutubeVideo,
        ...(linkable ? [GuideLink] : []),
        Markdown,
      ],
      content: initial,
      contentType: 'markdown',
      autofocus: autoFocus,
      editorProps: {
        attributes: { class: 'prose prose-stone max-w-none focus:outline-none prose-a:text-emerald-700', role: 'textbox', 'aria-multiline': 'true', 'aria-label': label },
        handleKeyDown: (_view, event) => live.current.keys(event),
        handlePaste: (_view, event) => live.current.takeImages(event.clipboardData?.files) || live.current.takeVideo(event.clipboardData?.getData('text/plain')),
        handleDrop: (view, event, _slice, moved) => {
          if (moved) return false
          const position = view.posAtCoords({ left: event.clientX, top: event.clientY })
          if (position) created.commands.setTextSelection(position.pos)
          return live.current.takeImages(event.dataTransfer?.files)
        },
      },
      onUpdate: () => live.current.write(created.getMarkdown()),
      onTransaction: ({ editor: current }) => {
        refresh()
        live.current.lookForLink(current)
      },
      onBlur: () => setMenu(null),
    })
    setEditor(created)
    // Une image qui finit d'arriver pousse la suite : les outils se replacent.
    const text = host.current!
    text.addEventListener('load', refresh, true)
    return () => {
      text.removeEventListener('load', refresh, true)
      created.destroy()
    }
    // Monté une fois : le texte de départ ne doit pas écraser la frappe.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  // De retour du Markdown, l'éditeur se recharge SANS le réécrire : ce qui a
  // été tapé à la main est ce qui sera enregistré.
  const toggleRaw = () => {
    if (raw) editor?.commands.setContent(markdown, { contentType: 'markdown', emitUpdate: false })
    setMenu(null)
    setRaw(!raw)
  }

  return (
    <div className="ui-field">
      <div
        ref={frame}
        className={`guide-editor ui-wr${dragging ? ' is-dragging' : ''}`}
        onFocus={() => setActive(true)}
        onBlur={(event) => {
          if (event.currentTarget.contains(event.relatedTarget)) return
          setActive(false)
          setAddress(null)
        }}
        onKeyDown={(event) => {
          if (!(event.metaKey || event.ctrlKey) || event.key.toLowerCase() !== 's') return
          event.preventDefault()
          event.currentTarget.closest('form')?.requestSubmit()
        }}
        onDragOver={(event) => {
          if (!event.dataTransfer.types.includes('Files')) return
          event.preventDefault()
          setDragging(true)
        }}
        onDragLeave={() => setDragging(false)}
        onDrop={(event) => {
          setDragging(false)
          // Déposée sur le Markdown : l'éditeur visuel ne la voit pas passer.
          if (raw && takeImages(event.dataTransfer.files)) event.preventDefault()
        }}
      >
        <div className="ui-wr-text" ref={host} hidden={raw} />
        {raw && (
          <textarea ref={source} className="ui-wr-raw" aria-label={`${label}, en Markdown`} rows={24} autoFocus value={markdown} onChange={(event) => write(event.target.value)} />
        )}
        {editor && !raw && (
          <WritingTools
            editor={editor}
            frame={frame}
            active={active}
            levels={[levels[0], levels[1] ?? levels[0]]}
            address={address}
            onAddress={setAddress}
            onImage={uploadImage ? () => file.current?.click() : undefined}
            onGuideLink={linkable ? () => editor.chain().focus().insertContent('[[').run() : undefined}
          />
        )}
        <input
          ref={file}
          type="file"
          accept="image/*"
          multiple
          hidden
          aria-label="Ajouter une image"
          onChange={(event) => {
            takeImages(event.target.files)
            event.target.value = ''
          }}
        />
        <div className="ui-wr-foot">
          <span role="status" className={status?.failed ? 'ui-error' : undefined}>
            {status?.text ?? hint({ raw, images: uploadImage !== undefined, links: linkable !== undefined })}
          </span>
          <button type="button" title="Voir et modifier le Markdown" aria-label="Voir et modifier le Markdown" aria-pressed={raw} onClick={toggleRaw}>
            {raw ? 'Revenir au texte' : 'Markdown'}
          </button>
        </div>
      </div>
      {menu && (
        <div className="guide-link-menu" role="listbox" aria-label="Chapitres du Guide" style={{ left: menu.left, top: menu.top, bottom: menu.bottom }} onMouseDown={(event) => event.preventDefault()}>
          {menu.items.map((item, index) => (
            <button key={`${item.section}-${item.title}`} type="button" role="option" aria-selected={index === choice} onClick={() => chooseLink(item)}>
              {item.title}
              <small>{item.section}</small>
            </button>
          ))}
        </div>
      )}
    </div>
  )
}

function hint({ raw, images, links }: { raw: boolean; images: boolean; links: boolean }) {
  if (raw) return 'Le texte tel qu’il est enregistré.'
  return ['Sélectionne du texte pour le mettre en forme, ou clique sur le + d’une ligne vide.', images ? 'Glisse ou colle une image, ou l’adresse d’une vidéo YouTube.' : 'Colle l’adresse d’une vidéo YouTube pour la voir ici.', links && 'Tape [[ pour lier un chapitre.'].filter(Boolean).join(' ')
}

const SUGGESTIONS = 8
// La hauteur d'une ligne de la liste : sans la place en dessous, elle s'ouvre au-dessus.
const MENU_ROW = 56

// Les chapitres dont le titre contient ce qui est tapé, et le titre lui-même
// s'il n'existe pas encore : le lien attendra la page.
export function suggestions(typed: string, linkable: Linkable[]): Linkable[] {
  const wanted = normalizeTitle(typed)
  const found = linkable.filter((page) => normalizeTitle(page.title).includes(wanted)).slice(0, SUGGESTIONS)
  if (typed.trim() && !linkable.some((page) => normalizeTitle(page.title) === wanted)) {
    found.push({ title: typed.trim(), section: 'Chapitre pas encore écrit : le lien l’attendra' })
  }
  return found
}
