import { Editor } from '@tiptap/core'
import Placeholder from '@tiptap/extension-placeholder'
import StarterKit from '@tiptap/starter-kit'
import { useEffect, useReducer, useRef, useState, type ReactNode } from 'react'

import { Icon } from '../ui'
import type { IconName } from '../ui/glyphs'
import { ALL_EMOJI } from './emoji'
import { fold } from './format'
import { Mention } from './mention'
import { Face, isTouch } from './parts'
import { PopBox } from './Pop'
import { store } from './store'
import type { Conversation, Message } from './types'

const MOD = /Mac|iPhone|iPad/.test(navigator.userAgent) ? '⌘' : 'Ctrl'

type Suggestion = { key: string; icon: ReactNode; label: ReactNode; insert: (editor: Editor) => object[] }
type Menu = { rows: Suggestion[]; from: number; to: number }
type Props = {
  // Range le brouillon et les fichiers en attente : `c12`, `t45`, `e78`.
  id: string
  label: string
  conv?: Conversation
  thread?: { root: number; also: string }
  editing?: Message
  // Flèche du haut dans un éditeur vide : reprendre son dernier message.
  onUp?: () => boolean
}

// L'éditeur d'un message (Tiptap, comme le Guide) : gras, listes, liens, code,
// mentions, emojis, fichiers. Entrée envoie ; au téléphone, dans une liste ou
// un bloc de code, elle va à la ligne.
export function Composer({ id, label, conv, thread, editing, onUp }: Props) {
  const host = useRef<HTMLDivElement>(null)
  const frame = useRef<HTMLDivElement>(null)
  const [editor, setEditor] = useState<Editor | null>(null)
  const [, refresh] = useReducer((count: number) => count + 1, 0)
  const [menu, setMenu] = useState<Menu | null>(null)
  const [choice, setChoice] = useState(0)
  const [also, setAlso] = useState(false)
  const [used, setUsed] = useState(false)
  const wide = !store.phone && store.nav.size === 'wide'
  const [format, setFormat] = useState(wide)
  useEffect(() => setFormat(wide), [wide])
  const files = editing ? [] : (store.uploads.get(id) ?? [])
  const blank = !editor || isBlank(editor)

  const send = () => {
    if (!editor || (blank && files.length === 0)) return
    const html = blank ? '' : editor.getHTML()
    if (editing) return store.saveEdit(editing.id, html)
    editor.commands.clearContent()
    store.setDraft(id, '')
    setMenu(null)
    setAlso(false)
    if (conv) store.post(conv, html, store.takeFiles(id), thread && { root: thread.root, also })
    editor.commands.focus()
  }

  const pick = (row: Suggestion | undefined) => {
    if (!row || !menu || !editor) return
    setMenu(null)
    editor.chain().focus().insertContentAt({ from: menu.from, to: menu.to }, row.insert(editor)).run()
  }

  const dismissed = useRef<number | null>(null)
  const suggest = (current: Editor) => {
    const { $from, empty } = current.state.selection
    const before = empty && !current.isActive('codeBlock') && !current.isActive('code') ? $from.parent.textBetween(Math.max(0, $from.parentOffset - 40), $from.parentOffset, null, '\ufffc') : ''
    const typed = /(?:^|[\s\u00a0(])([@#:])([\p{L}\d-]*)$/u.exec(before)
    const from = typed ? $from.pos - typed[2].length - 1 : null
    if (from !== dismissed.current) dismissed.current = null
    const room = editing ? store.convs.get(editing.convId) : conv
    if (!typed || from === null || from === dismissed.current || !room || !current.isFocused) return setMenu(null)
    const rows = suggestions(typed[1], fold(typed[2]), room)
    if (rows.length === 0) return setMenu(null)
    setChoice((index) => Math.min(index, rows.length - 1))
    setMenu({ rows, from, to: $from.pos })
  }

  const key = (event: KeyboardEvent): boolean => {
    if (event.isComposing || !editor) return false
    if (menu) {
      if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
        setChoice((choice + (event.key === 'ArrowDown' ? 1 : menu.rows.length - 1)) % menu.rows.length)
        return true
      }
      if (event.key === 'Enter' || event.key === 'Tab') {
        pick(menu.rows[choice])
        return true
      }
      if (event.key === 'Escape') {
        dismissed.current = menu.from
        setMenu(null)
        event.stopPropagation()
        return true
      }
    }
    const mod = event.metaKey || event.ctrlKey
    if (mod && event.key.toLowerCase() === 'k') {
      event.stopPropagation()
      link()
      return true
    }
    if (event.key === 'Escape' && editing) {
      event.stopPropagation()
      store.startEdit(null)
      return true
    }
    if (event.key === 'ArrowUp' && blank && files.length === 0) return onUp?.() ?? false
    if (event.key !== 'Enter' || event.shiftKey) return false
    if (!mod && (isTouch() || editor.isActive('listItem') || editor.isActive('codeBlock'))) return false
    send()
    return true
  }

  const link = () => {
    if (!editor) return
    const inside = editor.isActive('link')
    if (inside) editor.commands.extendMarkRange('link')
    const { from, to } = editor.state.selection
    store.show({
      kind: 'link',
      text: editor.state.doc.textBetween(from, to, ' '),
      href: inside ? String(editor.getAttributes('link').href) : '',
      done: (text, href) =>
        editor
          .chain()
          .focus()
          .insertContentAt({ from, to }, [{ type: 'text', text: text || href, marks: [{ type: 'link', attrs: { href } }] }])
          .unsetMark('link')
          .run(),
    })
  }

  const live = useRef({ key, suggest, id, conv, thread, editing, used })
  live.current = { key, suggest, id, conv, thread, editing, used }

  useEffect(() => {
    const created = new Editor({
      element: host.current!,
      extensions: [
        StarterKit.configure({ heading: false, horizontalRule: false, dropcursor: false, link: { openOnClick: false, autolink: true, defaultProtocol: 'https' } }),
        Placeholder.configure({ placeholder: label }),
        Mention,
      ],
      content: editing ? editing.html : (store.drafts[id] ?? ''),
      editorProps: {
        attributes: { class: 'mg-ed', role: 'textbox', 'aria-multiline': 'true', 'aria-label': label },
        handleKeyDown: (_view, event) => live.current.key(event),
        handlePaste: (_view, event) => {
          const pasted = event.clipboardData?.files
          if (!pasted?.length || editing) return false
          void store.addFiles(id, pasted)
          return true
        },
        // Déposé n'importe où dans la conversation : c'est elle qui s'en charge.
        handleDrop: (_view, event) => !!event.dataTransfer?.files.length,
      },
      onUpdate: ({ editor: current }) => {
        if (live.current.editing) return
        store.setDraft(id, isBlank(current) ? '' : current.getHTML())
        if (!isBlank(current) && live.current.conv) store.type(live.current.conv.id, live.current.thread?.root ?? null)
      },
      onTransaction: ({ editor: current }) => {
        refresh()
        live.current.suggest(current)
      },
      onFocus: () => setUsed(true),
      onBlur: () => setMenu(null),
    })
    setEditor(created)
    if (editing) created.commands.focus('end')
    return () => created.destroy()
    // Monté une fois par conversation (`key`), le texte de départ ne revient pas.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  // On vient d'ouvrir cette conversation, ou d'y ajouter un fichier. Au
  // téléphone, le clavier ne sort que si on touche l'éditeur.
  const { key: wanted, n } = store.focus
  const served = useRef(0)
  useEffect(() => {
    if (!editor || wanted !== id || served.current === n || isTouch()) return
    served.current = n
    editor.commands.focus('end')
  }, [editor, wanted, n, id])

  const on = (name: string) => editor?.isActive(name) ?? false
  const run = (act: (chain: ReturnType<Editor['chain']>) => ReturnType<Editor['chain']>) => () => editor && act(editor.chain().focus()).run()
  const tool = (icon: IconName, title: string, name: string, act: () => void) => (
    <button type="button" title={title} aria-label={title} aria-pressed={on(name)} onClick={act}>
      <Icon name={icon} size={18} />
    </button>
  )
  return (
    <div ref={frame} className={`mg-cp${format ? ' mg-f' : ''}`} data-composer={editing ? undefined : id}>
      <div className="mg-fmt" role="toolbar" aria-label="Mise en forme" onMouseDown={(event) => event.preventDefault()}>
        {tool('bold', `Gras (${MOD}+B)`, 'bold', run((chain) => chain.toggleBold()))}
        {tool('italic', `Italique (${MOD}+I)`, 'italic', run((chain) => chain.toggleItalic()))}
        {tool('underline', `Souligné (${MOD}+U)`, 'underline', run((chain) => chain.toggleUnderline()))}
        {tool('strike', 'Barré', 'strike', run((chain) => chain.toggleStrike()))}
        <i />
        {tool('link', 'Lien', 'link', link)}
        {tool('ol', 'Liste numérotée', 'orderedList', run((chain) => chain.toggleOrderedList()))}
        {tool('ul', 'Liste à puces', 'bulletList', run((chain) => chain.toggleBulletList()))}
        <i />
        {tool('quote', 'Citation', 'blockquote', run((chain) => chain.toggleBlockquote()))}
        {tool('code', 'Code', 'code', run((chain) => chain.toggleCode()))}
        {tool('codeblock', 'Bloc de code', 'codeBlock', run((chain) => chain.toggleCodeBlock()))}
      </div>
      <div ref={host} />
      {files.length > 0 && (
        <div className="mg-ats">
          {files.map((file) => (
            <div key={file.uid} className={file.error ? 'mg-bad' : undefined} title={file.error ?? file.name}>
              {file.kind === 'image' ? <img src={file.preview ?? file.src} alt="" /> : file.kind === 'video' ? <video src={`${file.src}#t=0.1`} muted playsInline /> : <Icon name="file" size={22} />}
              <span className="mg-cut">{file.error ? 'Pas envoyé' : file.name}</span>
              {file.progress < 1 && !file.error && <i style={{ width: `${Math.round(file.progress * 100)}%` }} />}
              <button type="button" className="mg-rm" aria-label={`Retirer ${file.name}`} onClick={() => store.removeFile(id, file.uid)}>
                <Icon name="x" size={14} />
              </button>
            </div>
          ))}
        </div>
      )}
      {thread && (
        <label className="mg-also">
          <input type="checkbox" checked={also} onChange={(event) => setAlso(event.target.checked)} />
          {thread.also}
        </label>
      )}
      <div className="mg-bar" onMouseDown={(event) => (event.target as HTMLElement).closest('button') && event.preventDefault()}>
        {!editing && (
          <label title="Joindre un fichier">
            <Icon name="plus" />
            <input
              className="ui-sr"
              type="file"
              multiple
              aria-label="Joindre un fichier"
              onChange={(event) => {
                void store.addFiles(id, [...(event.target.files ?? [])])
                event.target.value = ''
              }}
            />
          </label>
        )}
        <button type="button" title="Mise en forme" aria-label="Mise en forme" aria-expanded={format} onClick={() => setFormat(!format)}>
          <Icon name="type" />
        </button>
        <button type="button" title="Emoji" aria-label="Emoji" onClick={(event) => store.chooseEmoji(event.currentTarget, (emoji) => editor?.chain().focus().insertContent(emoji).run())}>
          <Icon name="smile" />
        </button>
        <button type="button" title="Mentionner quelqu’un" aria-label="Mentionner quelqu’un" onClick={() => editor && editor.chain().focus().insertContent(spaced(editor) ? '@' : ' @').run()}>
          <Icon name="at" />
        </button>
        <span className="mg-hint">
          <span>{used && !store.phone && (on('listItem') || on('codeBlock') ? `${MOD} + Entrée pour envoyer` : 'Maj + Entrée pour aller à la ligne')}</span>
        </span>
        {!editing && (
          <button type="button" className="mg-go" title="Envoyer" aria-label="Envoyer" disabled={blank && files.length === 0} onClick={send}>
            <Icon name="send" size={19} />
          </button>
        )}
      </div>
      {editing && (
        <div className="mg-edf">
          <button type="button" className="mg-btn" onClick={() => store.startEdit(null)}>
            Annuler
          </button>
          <button type="button" className="mg-btn mg-p" disabled={blank && editing.files.length === 0} onClick={send}>
            Enregistrer
          </button>
        </div>
      )}
      {menu && frame.current && (
        <PopBox anchor={frame.current} along onClose={() => setMenu(null)}>
          {menu.rows.map((row, index) => (
            <button key={row.key} type="button" className={`mg-mi${index === choice ? ' mg-on' : ''}`} onClick={() => pick(row)}>
              {row.icon}
              <span className="mg-cut">{row.label}</span>
            </button>
          ))}
        </PopBox>
      )}
    </div>
  )
}

// Rien d'écrit : ni texte, ni mention.
function isBlank(editor: Editor): boolean {
  if (editor.state.doc.textContent.trim()) return false
  let mention = false
  editor.state.doc.descendants((node) => void (mention ||= node.type.name === 'mention'))
  return !mention
}

const spaced = (editor: Editor) => {
  const { $from } = editor.state.selection
  return !/\S$/.test($from.parent.textBetween(0, $from.parentOffset, null, 'x'))
}

// @ une personne de la conversation, # un canal, : un emoji.
function suggestions(sign: string, typed: string, conv: Conversation): Suggestion[] {
  const text = (value: string) => ({ type: 'text', text: value })
  const at = (user: string, name: string) => () => [{ type: 'mention', attrs: { user, name } }, text('\u00a0')]
  if (sign === '@') {
    const everyone = conv.kind !== 'ping' && 'canal'.startsWith(typed)
    return [
      ...(everyone ? [{ key: 'all', icon: <Icon name="bell" size={18} />, label: <><b>@canal</b><small>Prévenir tout le monde</small></>, insert: at('all', 'canal') }] : []),
      ...store
        .others(conv)
        .filter((person) => person.active && fold(person.name).split(' ').some((word) => word.startsWith(typed)))
        .map((person) => ({ key: String(person.id), icon: <Face person={person} small />, label: person.name, insert: at(String(person.id), person.name) })),
    ].slice(0, 7)
  }
  if (sign === '#') {
    return [...store.convs.values()]
      .filter((other) => other.kind !== 'ping' && fold(other.name ?? '').includes(typed))
      .slice(0, 7)
      .map((other) => ({ key: String(other.id), icon: <Icon name={other.kind === 'private' ? 'lock' : 'hash'} size={17} />, label: other.name, insert: () => [{ ...text(`#${other.name}`), marks: [{ type: 'bold' }] }, text('\u00a0')] }))
  }
  if (typed.length < 2) return []
  return ALL_EMOJI.filter(([, words]) => words.split(' ').some((word) => word.startsWith(typed)))
    .slice(0, 7)
    .map(([emoji, words]) => ({ key: emoji, icon: <span style={{ fontSize: 20 }}>{emoji}</span>, label: words, insert: () => [text(`${emoji} `)] }))
}
