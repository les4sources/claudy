// LE BUREAU des Documents (Michael, 2026-11-12) : tout ce qu'on peut faire d'un
// fichier ou d'un dossier, où qu'il s'affiche.
//
// - Glisser un élément (ou toute la sélection) sur un dossier, sa tuile, l'arbre
//   ou une étape du chemin, l'y range.
// - Lâcher des fichiers venus de l'ordinateur les envoie dans le dossier ouvert,
//   ou dans celui sur lequel on les lâche. Un voile dit où ils vont arriver.
// - Les mêmes gestes sans glisser, au clavier et au téléphone : le menu ⋯, les
//   cases à cocher, « Envoyer des fichiers ».
//
// Rails vérifie et répond un message ; un refus (un dossier dans lui-même, un
// nom déjà pris) laisse la fenêtre ouverte, avec sa raison.
import { router } from '@inertiajs/react'
import { createContext, useContext, useEffect, useRef, useState, type DragEvent, type ReactNode } from 'react'

import { sendVisit } from '../../utils/visits'
import { Button, Dialog, Icon, SearchableSelect, SelectionBar, TextField, Toast, UnsavedGuard, type MenuItem } from '../ui'
import { choices } from './tree'
import type { DeskProps, FileRow, Item } from './types'

export const keyOf = (item: Pick<Item, 'kind' | 'id'>) => `${item.kind}:${item.id}`

// `null` : la racine.
type Place = { id: number | null; name: string }
type Asking = { what: 'rename'; item: Item } | { what: 'move'; items: Item[] } | { what: 'folder' } | { what: 'document' }

type DeskValue = DeskProps & {
  here: Place
  selected: Map<string, Item>
  selecting: boolean
  dragging: Item[] | null
  toggle: (items: Item[], on: boolean) => void
  ask: (asking: Asking) => void
  throwAway: (items: Item[]) => void
  send: (files: FileList | null) => void
  // À étaler sur ce qui se glisse, et sur ce qui reçoit.
  drag: (item: Item) => object
  drop: (place: Place) => object
}

const DeskContext = createContext<DeskValue | null>(null)

export function useDesk(): DeskValue {
  const desk = useContext(DeskContext)
  if (!desk) throw new Error('useDesk : la page n’est pas dans un <Desk>')
  return desk
}

const label = (place: Place) => (place.id === null ? 'Documents' : `« ${place.name} »`)
const ids = (items: Item[]) => ({
  folder_ids: items.filter((item) => item.kind === 'folder').map((item) => item.id),
  file_ids: items.filter((item) => item.kind === 'file').map((item) => item.id),
})
const hasFiles = (event: DragEvent) => event.dataTransfer.types.includes('Files')

// `receives` : la page montre un dossier, on peut y lâcher des fichiers.
export function Desk({ receives = false, children, ...props }: DeskProps & { receives?: boolean; children: ReactNode }) {
  const { canWrite, urls, path, maxSize } = props
  const open = path.at(-1)
  const here: Place = { id: open?.id ?? null, name: open?.name ?? 'Documents' }

  const [selected, setSelected] = useState<Map<string, Item>>(new Map())
  const [dragging, setDragging] = useState<Item[] | null>(null)
  const [over, setOver] = useState<number | null | undefined>(undefined)
  const [veil, setVeil] = useState<string | null>(null)
  const [asking, setAsking] = useState<Asking | null>(null)
  const [upload, setUpload] = useState<{ title: string; loaded: number; total: number } | null>(null)
  const [toast, setToast] = useState<string | null>(null)
  const veilTimer = useRef<number | undefined>(undefined)

  const clear = () => setSelected(new Map())
  const toggle = (items: Item[], on: boolean) => {
    const next = new Map(selected)
    items.forEach((item) => (on ? next.set(keyOf(item), item) : next.delete(keyOf(item))))
    setSelected(next)
  }

  useEffect(() => {
    const escape = (event: KeyboardEvent) => {
      if (event.key === 'Escape' && !event.defaultPrevented && !document.querySelector('dialog[open]')) clear()
    }
    window.addEventListener('keydown', escape)
    return () => {
      window.removeEventListener('keydown', escape)
      window.clearTimeout(veilTimer.current)
    }
  }, [])

  const move = (items: Item[], target: number | null) => sendVisit('patch', urls.move, { ...ids(items), target_folder_id: target ?? 'root' }).then(clear)
  const throwAway = (items: Item[]) => void sendVisit('post', urls.throw, ids(items)).then(clear).catch(() => {})

  // Le voile se retire de lui-même quand plus rien ne survole la page :
  // chaque `dragover` relance la minuterie.
  const showVeil = (text: string) => {
    setVeil(text)
    window.clearTimeout(veilTimer.current)
    veilTimer.current = window.setTimeout(() => (setVeil(null), setOver(undefined)), 180)
  }

  const send = (list: FileList | null, place: Place = here) => {
    const files = Array.from(list ?? [])
    const tooBig = files.filter((file) => file.size > maxSize)
    const ready = files.filter((file) => file.size <= maxSize)
    if (tooBig.length > 0) {
      setToast(`${tooBig.map((file) => file.name).join(', ')} : trop lourd (${Math.round(maxSize / 1048576)} Mo au plus par fichier).`)
    }
    if (ready.length === 0) return

    const failed = (text: string) => (setToast(text), false)
    // Écrit à la main : Inertia nommerait les fichiers `files[0]`, `files[1]`…,
    // que Rails lit comme un objet et pas comme une liste.
    const data = new FormData()
    data.append('folder_id', String(place.id ?? ''))
    if (place.id !== here.id) data.append('stay', '1')
    ready.forEach((file) => data.append('files[]', file, file.name))
    router.post(
      urls.upload,
      data,
      {
        // Trier ou cocher pendant l'envoi ne doit pas l'interrompre.
        async: true,
        preserveScroll: true,
        preserveState: true,
        onStart: () =>
          setUpload({
            title: ready.length > 1 ? `Envoi de ${ready.length} fichiers dans ${label(place)}…` : `Envoi de ${ready[0].name}…`,
            loaded: 0,
            total: ready.reduce((sum, file) => sum + file.size, 0),
          }),
        onProgress: (event) => event?.total && setUpload((now) => now && { ...now, loaded: event.loaded, total: event.total ?? now.total }),
        onHttpException: (response) =>
          failed(
            response.status === 413
              ? 'Le serveur a refusé un envoi aussi lourd : essaie avec moins de fichiers à la fois.'
              : 'L’envoi n’a pas abouti. Réessaie.',
          ),
        onNetworkError: () => failed('L’envoi n’a pas abouti (connexion coupée ?). Réessaie.'),
        onFinish: () => setUpload(null),
      },
    )
  }

  const drag = (item: Item) =>
    canWrite && {
      draggable: true,
      onDragStart: (event: DragEvent<HTMLElement>) => {
        const items = selected.has(keyOf(item)) ? [...selected.values()] : [item]
        event.dataTransfer.effectAllowed = 'move'
        event.dataTransfer.setData('text/plain', items.map(({ name }) => name).join('\n'))
        showGhost(event, items.length > 1 ? `${items.length} éléments` : item.name)
        // Au tour suivant : Chrome abandonne le geste si la page change ici.
        window.setTimeout(() => setDragging(items), 0)
      },
      onDragEnd: () => (setDragging(null), setOver(undefined)),
    }

  const drop = (place: Place) => {
    if (!canWrite) return {}
    // Un dossier ne se range pas dans lui-même.
    const itself = dragging?.some((item) => item.kind === 'folder' && item.id === place.id)
    return {
      'data-over': over === place.id || undefined,
      onDragOver: (event: DragEvent) => {
        if (itself || (!dragging && !hasFiles(event))) return
        event.preventDefault()
        event.stopPropagation()
        event.dataTransfer.dropEffect = dragging ? 'move' : 'copy'
        setOver(place.id)
        if (!dragging) showVeil(label(place))
      },
      onDragLeave: () => setOver(undefined),
      onDrop: (event: DragEvent) => {
        if (itself || (!dragging && !hasFiles(event))) return
        event.preventDefault()
        event.stopPropagation()
        setOver(undefined)
        if (dragging) {
          setDragging(null)
          move(dragging, place.id).catch(() => {})
        } else {
          setVeil(null)
          send(event.dataTransfer.files, place)
        }
      },
    }
  }

  const catches = canWrite && receives
  const chosen = [...selected.values()]
  return (
    <DeskContext.Provider
      value={{ ...props, here, selected, selecting: selected.size > 0, dragging, toggle, ask: setAsking, throwAway, send: (files) => send(files), drag: (item) => drag(item) || {}, drop }}
    >
      <div
        className={`ui-docs${dragging ? ' is-dragging-items' : ''}${chosen.length > 0 ? ' is-selecting' : ''}`}
        onDragOver={(event) => {
          if (!catches || dragging || !hasFiles(event)) return
          event.preventDefault()
          event.dataTransfer.dropEffect = 'copy'
          showVeil(label(here))
        }}
        onDrop={(event) => {
          if (!catches || dragging || !hasFiles(event)) return
          event.preventDefault()
          setVeil(null)
          send(event.dataTransfer.files)
        }}
      >
        {children}
      </div>

      <SelectionBar
        items={chosen.map((item) => ({ id: keyOf(item), label: item.name }))}
        onRemove={(key) => toggle(chosen.filter((item) => keyOf(item) === key), false)}
        onClear={clear}
      >
        <Button small icon="folder_move" onClick={() => setAsking({ what: 'move', items: chosen })}>
          Déplacer
        </Button>
        <Button small icon="trash" onClick={() => throwAway(chosen)}>
          Mettre à la corbeille
        </Button>
      </SelectionBar>

      {asking?.what === 'folder' && <NewFolder parent={here} url={urls.folders} onClose={() => setAsking(null)} />}
      {asking?.what === 'document' && <NewDocument parent={here} url={urls.write} onClose={() => setAsking(null)} />}
      {asking?.what === 'rename' && <Rename item={asking.item} onClose={() => setAsking(null)} />}
      {asking?.what === 'move' && <MoveTo items={asking.items} nodes={props.tree.nodes} move={move} onClose={() => setAsking(null)} />}

      {veil && (
        <div className="ui-docs-veil" aria-hidden="true">
          <div className="ui-docs-veil-b">
            <Icon name="upload" size={34} />
            <p className="ui-docs-veil-t">Dépose pour envoyer dans {veil}</p>
          </div>
        </div>
      )}
      {upload && (
        <div className="ui-docs-up" role="status">
          <p className="ui-docs-up-h">
            <Icon name="upload" size={18} />
            <span>{upload.title}</span>
          </p>
          <div className="ui-bar ui-bar-l">
            <span className="ui-docs-up-fill" style={{ width: `${Math.round((upload.loaded / upload.total) * 100)}%` }} />
          </div>
          <p className="ui-muted ui-small">
            {humanSize(upload.loaded)} sur {humanSize(upload.total)}
          </p>
        </div>
      )}
      <UnsavedGuard dirty={upload !== null} wording={UPLOADING} />
      <Toast message={toast} onClose={() => setToast(null)} />
    </DeskContext.Provider>
  )
}

const UPLOADING = {
  title: 'Quitter pendant l’envoi ?',
  text: 'Tes fichiers sont encore en route ; ils n’arriveront pas si tu quittes la page.',
  leave: 'Quitter quand même',
  stay: 'Attendre la fin',
}

// Un document Markdown se télécharge dans le format qu'on veut (Michael, 2026-12-30).
export function downloadChoices({ downloadUrl, exports }: FileRow, before = ''): MenuItem[] {
  if (!exports) return []
  return [
    { label: `${before}Markdown (.md)`, icon: 'download', href: downloadUrl },
    { label: `${before}PDF (.pdf)`, icon: 'download', href: exports.pdf },
    { label: `${before}OpenOffice (.odt)`, icon: 'download', href: exports.odt },
  ]
}

// Le menu ⋯ d'un fichier ou d'un dossier.
export function useItemMenu() {
  const { ask, throwAway } = useDesk()
  return (item: Item, file?: FileRow): MenuItem[] => [
    ...(file ? (file.exports ? downloadChoices(file, 'Télécharger en ') : [{ label: 'Télécharger', icon: 'download' as const, href: file.downloadUrl }]) : []),
    { label: 'Renommer', icon: 'pencil', onSelect: () => ask({ what: 'rename', item }) },
    { label: 'Déplacer vers…', icon: 'folder_move', onSelect: () => ask({ what: 'move', items: [item] }) },
    { label: 'Mettre à la corbeille', icon: 'trash', danger: true, onSelect: () => throwAway([item]) },
  ]
}

// Une fenêtre à un champ : elle se ferme quand Rails a dit oui.
function Ask({
  title,
  over,
  submit,
  ready,
  dirty,
  onSubmit,
  onClose,
  children,
}: {
  title: string
  over: string
  submit: string
  ready: boolean
  dirty: boolean
  onSubmit: () => Promise<void>
  onClose: () => void
  children: ReactNode
}) {
  const [busy, setBusy] = useState(false)
  const send = async () => {
    if (!ready || busy) return
    setBusy(true)
    try {
      await onSubmit()
      onClose()
    } catch {
      setBusy(false)
    }
  }
  return (
    <Dialog
      open
      onClose={onClose}
      title={title}
      over={over}
      dirty={dirty && !busy}
      footer={
        <>
          <Button variant="primary" loading={busy} disabled={!ready} onClick={() => void send()}>
            {submit}
          </Button>
          <Button variant="ghost" onClick={onClose}>
            Annuler
          </Button>
        </>
      }
    >
      <form
        noValidate
        onSubmit={(event) => {
          event.preventDefault()
          void send()
        }}
      >
        {children}
      </form>
    </Dialog>
  )
}

function NewFolder({ parent, url, onClose }: { parent: Place; url: string; onClose: () => void }) {
  const [name, setName] = useState('')
  return (
    <Ask
      title="Nouveau dossier"
      over={parent.id === null ? 'À la racine des documents' : `Dans « ${parent.name} »`}
      submit="Créer le dossier"
      ready={name.trim() !== ''}
      dirty={name !== ''}
      onSubmit={() => sendVisit('post', url, { folder: { name, parent_id: parent.id ?? '' } })}
      onClose={onClose}
    >
      <TextField label="Nom du dossier" placeholder="Contrats, Statuts, Assurances…" maxLength={180} autoComplete="off" data-autofocus value={name} onChange={(event) => setName(event.target.value)} />
    </Ask>
  )
}

// Un document écrit dans Claudy : Rails le crée vide et mène à son éditeur.
function NewDocument({ parent, url, onClose }: { parent: Place; url: string; onClose: () => void }) {
  const [name, setName] = useState('')
  return (
    <Ask
      title="Nouveau document"
      over={parent.id === null ? 'À la racine des documents' : `Dans « ${parent.name} »`}
      submit="Créer et écrire"
      ready={name.trim() !== ''}
      dirty={name !== ''}
      onSubmit={() => sendVisit('post', url, { name, folder_id: parent.id ?? '' }, { preserveScroll: false })}
      onClose={onClose}
    >
      <TextField label="Nom du document" placeholder="Compte-rendu, procédure, liste…" maxLength={170} autoComplete="off" data-autofocus value={name} onChange={(event) => setName(event.target.value)} />
    </Ask>
  )
}

function Rename({ item, onClose }: { item: Item; onClose: () => void }) {
  const [name, setName] = useState(item.name)
  const ready = useRef(false)
  return (
    <Ask
      title={item.kind === 'folder' ? 'Renommer le dossier' : 'Renommer le fichier'}
      over={item.name}
      submit="Renommer"
      ready={name.trim() !== ''}
      dirty={name !== item.name}
      onSubmit={() => sendVisit('patch', item.url, { [item.kind]: { name } })}
      onClose={onClose}
    >
      <TextField
        data-autofocus
        label="Nouveau nom"
        hint={item.kind === 'file' ? 'L’extension du fichier reste la même.' : undefined}
        maxLength={180}
        autoComplete="off"
        value={name}
        // Le nom sans l'extension est présélectionné : on retape le nom, pas le « .pdf ».
        onFocus={(event) => {
          if (ready.current) return
          ready.current = true
          const dot = item.kind === 'file' ? item.name.lastIndexOf('.') : -1
          event.target.setSelectionRange(0, dot > 0 ? dot : item.name.length)
        }}
        onChange={(event) => setName(event.target.value)}
      />
    </Ask>
  )
}

function MoveTo({ items, nodes, move, onClose }: { items: Item[]; nodes: DeskProps['tree']['nodes']; move: (items: Item[], target: number | null) => Promise<void>; onClose: () => void }) {
  const [target, setTarget] = useState('')
  const moved = items.filter((item) => item.kind === 'folder').map((item) => item.id)
  return (
    <Ask
      title="Déplacer vers…"
      over={items.length > 1 ? `${items.length} éléments choisis` : items[0].name}
      submit="Déplacer"
      ready={target !== ''}
      dirty={false}
      onSubmit={() => move(items, target === 'root' ? null : Number(target))}
      onClose={onClose}
    >
      <SearchableSelect label="Dossier d’arrivée" placeholder="Chercher un dossier…" options={choices(nodes, moved)} value={target} onChange={setTarget} />
    </Ask>
  )
}

// L'étiquette sous le curseur pendant qu'on glisse.
function showGhost(event: DragEvent, text: string) {
  const ghost = document.createElement('div')
  ghost.className = 'ui-docs-ghost'
  ghost.textContent = text
  document.body.appendChild(ghost)
  event.dataTransfer.setDragImage(ghost, 16, 16)
  window.setTimeout(() => ghost.remove(), 0)
}

function humanSize(bytes: number): string {
  if (bytes < 1024) return `${bytes} o`
  if (bytes < 1048576) return `${Math.round(bytes / 1024)} ko`
  return `${(bytes / 1048576).toFixed(1).replace('.', ',')} Mo`
}
