// Ce que toutes les fiches de la carte partagent : le cadre, les photos, le pied
// de formulaire, les suppressions.
import { useEffect, useId, useRef, useState, type FormEvent, type ReactNode } from 'react'

import { plural } from '../../../utils/plural'
import { Button, Confirm, Gallery, Icon, IconButton, Notice, PlayBadge, type Photo } from '../../ui'
import { uploadPhotos } from './api'
import { useGesture, useSheet } from './context'
import type { SheetPhoto } from './types'

// `over` : la sorte d'objet, au-dessus de son nom ; `color` : la pastille d'un réseau.
export function SheetFrame({ over, color, title, aside, children }: { over: string; color?: string | null; title: ReactNode; aside?: ReactNode; children: ReactNode }) {
  const { view, message } = useSheet()
  return (
    <section className="ui-ms" aria-label={over}>
      <header className="ui-ms-h">
        <div>
          <p className="ui-ms-over">
            {color && <i className="ui-map-dot" style={{ background: color }} />}
            {over}
          </p>
          <h2>{title}</h2>
          {aside}
        </div>
        <IconButton icon="x" label="Fermer la fiche" onClick={() => view.act((map) => map.closePanel())} />
      </header>
      <div className="ui-ms-b">
        <div role="status">{message && <Notice tone="ok">{message}</Notice>}</div>
        {children}
      </div>
    </section>
  )
}

export function Part({ title, count, aside, children }: { title: string; count?: number; aside?: ReactNode; children: ReactNode }) {
  return (
    <section className="ui-ms-part">
      <div className="ui-ms-part-h">
        <h3>
          {title}
          {count !== undefined && count > 0 && <span className="ui-tab-n">{count}</span>}
        </h3>
        {aside}
      </div>
      {children}
    </section>
  )
}

export function Errors({ errors }: { errors: string[] }) {
  if (errors.length === 0) return null
  return (
    <Notice tone="no">
      {errors.length === 1 ? (
        errors[0]
      ) : (
        <ul className="ui-ms-errs">
          {errors.map((error) => (
            <li key={error}>{error}</li>
          ))}
        </ul>
      )}
    </Notice>
  )
}

// Un formulaire de la fiche. En lecture seule, tout se lit et rien ne s'écrit.
export function SheetForm({ canEdit, errors, onSubmit, children, footer }: { canEdit: boolean; errors: string[]; onSubmit: () => void; children: ReactNode; footer: ReactNode }) {
  function submit(event: FormEvent) {
    event.preventDefault()
    onSubmit()
  }
  return (
    <form className="ui-ms-form" onSubmit={submit}>
      <fieldset disabled={!canEdit}>{children}</fieldset>
      <Errors errors={errors} />
      {canEdit && <div className="ui-ms-foot">{footer}</div>}
    </form>
  )
}

// Un bouton rouge et sa question.
export function Remove({ label, question, children, confirmLabel = 'Supprimer', url }: { label: string; question: string; children?: ReactNode; confirmLabel?: string; url: string }) {
  const [asking, setAsking] = useState(false)
  const { errors, busy, run } = useGesture()
  return (
    <>
      <Button small variant="ghost" icon="trash" onClick={() => setAsking(true)}>
        {label}
      </Button>
      <Errors errors={errors} />
      <Confirm
        open={asking}
        title={question}
        confirmLabel={confirmLabel}
        danger
        busy={busy}
        onCancel={() => setAsking(false)}
        onConfirm={() => void run(url, 'delete').then(() => setAsking(false))}
      >
        {children}
      </Confirm>
    </>
  )
}

export function Audit({ lines }: { lines: string[] }) {
  if (lines.length === 0) return null
  return (
    <div className="ui-ms-audit">
      {lines.map((line) => (
        <p key={line}>{line}</p>
      ))}
    </div>
  )
}

// ── Photos et vidéos ──────────────────────────────────────────────────────────────────

// Celles de la fiche, la première en grand. `credit` et `remote` : les photos
// restées chez leur source, qu'on montre sans pouvoir les retirer.
export function Photos({ photos, canEdit, remote = [], credit }: { photos: SheetPhoto[]; canEdit: boolean; remote?: Photo[]; credit?: string }) {
  const [asked, setAsked] = useState<SheetPhoto | null>(null)
  const { errors, busy, run } = useGesture()
  return (
    <>
      {photos.length > 0 && <Gallery cover label="Photos et vidéos" photos={photos} onRemove={canEdit ? (photo) => setAsked(photo as SheetPhoto) : undefined} />}
      {remote.length > 0 && (
        <>
          <Gallery cover={photos.length === 0} label={credit ?? 'Photos'} photos={remote} />
          {credit && <p className="ui-hint">{credit}</p>}
        </>
      )}
      <Errors errors={errors} />
      <Confirm
        open={asked !== null}
        title={asked?.video ? 'Retirer cette vidéo ?' : 'Retirer cette photo ?'}
        confirmLabel="Retirer"
        danger
        busy={busy}
        onCancel={() => setAsked(null)}
        onConfirm={() => asked && void run(asked.removeUrl, 'delete').then(() => setAsked(null))}
      />
    </>
  )
}

export type PickedPhotos = {
  files: File[]
  // Ce qui n'a pas pu être pris (trop lourd), à dire sous le bouton.
  refused: string[]
  percent: number | null
  add: (files: File[], maxSize?: number) => void
  drop: (file: File) => void
  clear: () => void
  // Les envoie et rend leurs identifiants, à joindre au formulaire.
  upload: () => Promise<string[]>
}

// Les photos prises s'ajoutent l'une après l'autre et partent avec le formulaire.
export function usePhotos(): PickedPhotos {
  const { view } = useSheet()
  const [files, setFiles] = useState<File[]>([])
  const [refused, setRefused] = useState<string[]>([])
  const [percent, setPercent] = useState<number | null>(null)
  const same = (a: File, b: File) => a.name === b.name && a.size === b.size && a.lastModified === b.lastModified
  return {
    files,
    refused,
    percent,
    add(more, maxSize = Infinity) {
      const heavy = more.filter((file) => file.size > maxSize)
      setRefused(heavy.map((file) => `« ${file.name} » dépasse ${Math.round(maxSize / 1024 / 1024)} Mo : raccourcis la vidéo ou réduis sa qualité.`))
      setFiles((now) => [...now, ...more.filter((file) => !heavy.includes(file) && !now.some((other) => same(file, other)))])
    },
    drop: (file) => setFiles((now) => now.filter((other) => other !== file)),
    clear() {
      setFiles([])
      setRefused([])
    },
    async upload() {
      if (files.length === 0) return []
      setPercent(0)
      try {
        return await uploadPhotos(files, view.options.urls.uploads, setPercent)
      } finally {
        setPercent(null)
      }
    },
  }
}

export function PhotoPicker({ photos, accept, maxSize }: { photos: PickedPhotos; accept: string; maxSize?: number }) {
  const id = useId()
  const { files } = photos
  return (
    <div className="ui-ms-pick">
      {files.length > 0 && (
        <ul className="ui-gal">
          {files.map((file) => (
            <li key={`${file.name}-${file.size}-${file.lastModified}`}>
              <Preview file={file} />
              <button type="button" className="ui-gal-x" aria-label={`Ne pas joindre ${file.name}`} onClick={() => photos.drop(file)}>
                <Icon name="x" size={14} />
              </button>
            </li>
          ))}
        </ul>
      )}
      <label className="ui-ms-add" htmlFor={id}>
        <Icon name="plus" size={16} />
        {files.length > 0 ? 'Ajouter un autre fichier' : 'Ajouter une photo ou une vidéo'}
        <input
          id={id}
          type="file"
          className="ui-sr"
          accept={accept}
          multiple
          onChange={(event) => {
            photos.add(Array.from(event.target.files ?? []), maxSize)
            event.target.value = ''
          }}
        />
      </label>
      {files.length > 0 && <p className="ui-hint">{plural(files.length, 'fichier prêt', 'fichiers prêts')}, à envoyer en enregistrant.</p>}
      <Errors errors={photos.refused} />
    </div>
  )
}

function Preview({ file }: { file: File }) {
  const [url, setUrl] = useState<string>()
  useEffect(() => {
    const made = URL.createObjectURL(file)
    setUrl(made)
    return () => URL.revokeObjectURL(made)
  }, [file])
  return (
    <span className="ui-gal-i">
      {url && !file.type.startsWith('video/') && <img src={url} alt={file.name} />}
      {url && file.type.startsWith('video/') && (
        <>
          <video src={`${url}#t=0.1`} preload="metadata" muted playsInline aria-label={file.name} />
          <PlayBadge />
        </>
      )}
    </span>
  )
}

export function SaveButton({ busy, photos, children }: { busy: boolean; photos?: PickedPhotos; children: ReactNode }) {
  return (
    <Button type="submit" variant="primary" loading={busy}>
      {typeof photos?.percent === 'number' ? `Envoi… ${photos.percent} %` : children}
    </Button>
  )
}

// Un texte sur plusieurs lignes, tel qu'il a été écrit.
export function Prose({ text }: { text: string }) {
  return <p className="ui-ms-prose">{text}</p>
}

// ── Suggestions ─────────────────────────────────────────────────────────────

export type Suggestion = { key: string; label: string; detail?: string | null }

// Un champ libre qui propose ce qui existe déjà : on peut toujours taper autre
// chose (`createLabel` le dit). ↑ ↓ pour parcourir, Entrée pour prendre.
export function Suggest<T extends Suggestion>({
  label, value, onType, onPick, load, createLabel, hint, ...input
}: {
  label: string
  value: string
  onType: (text: string) => void
  onPick: (choice: T) => void
  load: (query: string) => Promise<T[]>
  createLabel?: (text: string) => string
  hint?: string
  placeholder?: string
  required?: boolean
  maxLength?: number
}) {
  const id = useId()
  const [choices, setChoices] = useState<T[]>([])
  const [open, setOpen] = useState(false)
  const [active, setActive] = useState(-1)
  const turn = useRef(0)
  const wait = useRef<ReturnType<typeof setTimeout>>(undefined)
  useEffect(() => () => clearTimeout(wait.current), [])

  function search(text: string, delay: number) {
    clearTimeout(wait.current)
    const mine = ++turn.current
    wait.current = setTimeout(async () => {
      // Réseau de terrain : sans réponse, le champ reste un champ libre.
      const found = await load(text.trim()).catch(() => [])
      if (mine !== turn.current) return
      setChoices(found)
      setActive(-1)
      setOpen(true)
    }, delay)
  }

  const typed = value.trim()
  const fresh = createLabel && typed && !choices.some((choice) => choice.label.toLowerCase() === typed.toLowerCase())
  const count = choices.length + (fresh ? 1 : 0)
  const shown = open && count > 0

  function close() {
    turn.current += 1
    clearTimeout(wait.current)
    setOpen(false)
  }

  function take(index: number) {
    const choice = choices[index]
    if (choice) onPick(choice)
    close()
  }

  return (
    <div className="ui-field">
      <label className="ui-label" htmlFor={id}>
        {label}
      </label>
      <div className="ui-ms-sug">
        <input
          id={id}
          type="text"
          className="ui-input"
          role="combobox"
          autoComplete="off"
          autoCorrect="off"
          spellCheck={false}
          aria-autocomplete="list"
          aria-expanded={shown}
          aria-controls={`${id}-list`}
          aria-activedescendant={shown && active >= 0 ? `${id}-${active}` : undefined}
          value={value}
          onChange={(event) => {
            onType(event.target.value)
            search(event.target.value, 150)
          }}
          onFocus={() => search(value, 0)}
          onBlur={close}
          onKeyDown={(event) => {
            if (!shown) return
            if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
              event.preventDefault()
              setActive((active + (event.key === 'ArrowDown' ? 1 : -1) + count) % count)
            } else if (event.key === 'Enter' && active >= 0) {
              event.preventDefault()
              take(active)
            } else if (event.key === 'Escape') {
              event.stopPropagation()
              close()
            }
          }}
          {...input}
        />
        <ul id={`${id}-list`} role="listbox" aria-label={label} hidden={!shown}>
          {choices.map((choice, index) => (
            <li
              key={choice.key}
              id={`${id}-${index}`}
              role="option"
              aria-selected={index === active}
              // `mousedown` : le champ perdrait le focus, et la liste, avant le clic.
              onMouseDown={(event) => {
                event.preventDefault()
                take(index)
              }}
            >
              <span>{choice.label}</span>
              {choice.detail && <small>{choice.detail}</small>}
            </li>
          ))}
          {fresh && (
            <li
              id={`${id}-${choices.length}`}
              role="option"
              aria-selected={active === choices.length}
              className="is-new"
              onMouseDown={(event) => {
                event.preventDefault()
                close()
              }}
            >
              {createLabel(typed)}
            </li>
          )}
        </ul>
      </div>
      {hint && <p className="ui-hint">{hint}</p>}
    </div>
  )
}

// Ces recherches (les espèces relevées) existaient avant les fiches : elles
// répondent dans le JSON courant.
export async function search<T>(url: string, params: Record<string, string>): Promise<T[]> {
  const query = new URLSearchParams(Object.entries(params).filter(([, value]) => value !== ''))
  const response = await fetch(`${url}?${query}`, { headers: { Accept: 'application/json' }, credentials: 'same-origin' })
  return response.ok ? ((await response.json()) as T[]) : []
}
