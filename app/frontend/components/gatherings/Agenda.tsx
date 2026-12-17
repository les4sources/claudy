// L'ordre du jour en quatre temps : une carte par temps, un temps vide replié
// en une ligne. Les points se glissent d'un temps à l'autre (ou montent et
// descendent depuis leur menu, au clavier) : `reorder` reçoit le nouvel ordre
// de la liste d'arrivée.
import { router } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { RichTextView } from '../ui'
import { AgendaPoint, type PointContext } from './AgendaPoint'
import { reorderIds } from './progress'
import type { AgendaList, PageProps } from './types'

const keep = { preserveScroll: true, preserveState: true } as const

export function ProgressBar({ lists }: { lists: AgendaList[] }) {
  const filled = lists.filter((list) => list.items.length > 0)
  const done = filled.reduce((sum, list) => sum + list.items.filter((item) => item.done).length, 0)
  const total = filled.reduce((sum, list) => sum + list.items.length, 0)
  if (total === 0) return null

  return (
    <section className="ui-card gm-progress" aria-label="Avancement de l’ordre du jour">
      <div className="gm-progress-h">
        <h2 className="ui-h3">Avancement de l’ordre du jour</h2>
        <span className="gm-muted">
          {done} sur {total} {total === 1 ? 'point traité' : 'points traités'}
        </span>
      </div>
      <div className="gm-bar" aria-hidden="true">
        {filled.map((list) => {
          const listDone = list.items.filter((item) => item.done).length
          return (
            <span key={list.key} className="gm-bar-seg" style={{ flex: list.items.length }} title={`${list.label} : ${listDone} sur ${list.items.length}`}>
              <span className="gm-bar-fill" style={{ width: `${(listDone / list.items.length) * 100}%` }} />
            </span>
          )
        })}
      </div>
      <div className="gm-progress-l">
        {lists.map((list) => {
          const listDone = list.items.filter((item) => item.done).length
          const complete = list.items.length > 0 && listDone === list.items.length
          return (
            <span key={list.key} className={complete ? 'is-done' : undefined}>
              {complete && '✓ '}
              {list.label} {list.items.length === 0 ? '· aucun point' : `${listDone}/${list.items.length}`}
            </span>
          )
        })}
      </div>
    </section>
  )
}

function AddPointForm({ url, list, onDone }: { url: string; list: AgendaList; onDone: () => void }) {
  const [title, setTitle] = useState('')
  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (!title.trim()) return
    router.post(url, { agenda_item: { title: title.trim(), list: list.key } }, { ...keep, onSuccess: () => setTitle('') })
  }
  return (
    <form className="gm-add" onSubmit={submit}>
      <label className="ui-sr" htmlFor={`gm-add-${list.key}`}>
        Nouveau point en {list.label}
      </label>
      <input
        id={`gm-add-${list.key}`}
        className="ui-input"
        autoFocus
        value={title}
        onChange={(event) => setTitle(event.target.value)}
        placeholder={`Un point en ${list.label.toLowerCase()}…`}
      />
      <button className="ui-btn ui-btn-s ui-btn-p" type="submit">
        Ajouter
      </button>
      <button className="ui-btn ui-btn-s gm-ghost" type="button" onClick={onDone}>
        Fermer
      </button>
    </form>
  )
}

export function Agenda({ props, context }: { props: PageProps; context: PointContext }) {
  const { lists, urls, postponedNotes } = props
  const [open, setOpen] = useState<number | null>(null)
  const [adding, setAdding] = useState<string | null>(null)
  const [dragged, setDragged] = useState<number | null>(null)

  // Pose le point glissé avant `beforeId` (ou en fin) de la liste `list`.
  const drop = (list: AgendaList, beforeId: number | null) => {
    if (dragged === null || dragged === beforeId) return
    const ids = reorderIds(
      list.items.map((item) => item.id),
      dragged,
      beforeId,
    )
    setDragged(null)
    router.patch(urls.reorder, { list: list.key, ids }, keep)
  }

  const move = (list: AgendaList, index: number, direction: -1 | 1) => {
    const ids = list.items.map((item) => item.id)
    const [id] = ids.splice(index, 1)
    ids.splice(index + direction, 0, id)
    router.patch(urls.reorder, { list: list.key, ids }, keep)
  }

  return (
    <div className="gm-agenda">
      {lists.map((list, listIndex) => {
        const done = list.items.filter((item) => item.done).length
        const number = listIndex + 1
        if (list.items.length === 0) {
          return (
            <div
              key={list.key}
              className={`gm-empty-list${dragged !== null ? ' is-target' : ''}`}
              onDragOver={(event) => event.preventDefault()}
              onDrop={(event) => {
                event.preventDefault()
                drop(list, null)
              }}
            >
              {adding === list.key ? (
                <AddPointForm url={urls.createPoint} list={list} onDone={() => setAdding(null)} />
              ) : (
                <>
                  <span className="gm-num is-empty">{number}</span>
                  <span className="gm-empty-t">{list.label}</span>
                  <span className="gm-muted">· aucun point</span>
                  <button type="button" className="ui-btn ui-btn-s gm-ghost gm-push" onClick={() => setAdding(list.key)}>
                    + Ajouter un point
                  </button>
                </>
              )}
            </div>
          )
        }
        return (
          <section key={list.key} className="ui-card gm-list" aria-labelledby={`gm-list-${list.key}`}>
            <header className="gm-list-h">
              <span className="gm-num">{number}</span>
              <div className="gm-list-t">
                <h2 className="ui-h2" id={`gm-list-${list.key}`}>
                  {list.label} <span className="gm-count">{done} sur {list.items.length} traités</span>
                </h2>
                <span className="gm-muted">{list.hint}</span>
              </div>
              <button type="button" className="ui-btn ui-btn-s gm-ghost" onClick={() => setAdding(list.key)}>
                + Ajouter un point
              </button>
            </header>
            <ul className="gm-points">
              {list.items.map((point, index) => (
                <AgendaPoint
                  key={point.id}
                  point={point}
                  list={list}
                  open={open === point.id}
                  onToggleOpen={() => setOpen(open === point.id ? null : point.id)}
                  context={context}
                  onMove={(direction) => move(list, index, direction)}
                  dragging={dragged === point.id}
                  onDragStart={() => setDragged(point.id)}
                  onDragEnd={() => setDragged(null)}
                  onDropBefore={() => drop(list, point.id)}
                />
              ))}
              {dragged !== null && (
                <li
                  className="gm-drop-end"
                  onDragOver={(event) => event.preventDefault()}
                  onDrop={(event) => {
                    event.preventDefault()
                    drop(list, null)
                  }}
                >
                  Déposer en fin de {list.label.toLowerCase()}
                </li>
              )}
            </ul>
            {adding === list.key && (
              <div className="gm-list-add">
                <AddPointForm url={urls.createPoint} list={list} onDone={() => setAdding(null)} />
              </div>
            )}
          </section>
        )
      })}

      {postponedNotes.length > 0 && (
        <section className="ui-card gm-list" aria-labelledby="gm-postponed">
          <header className="gm-list-h">
            <div className="gm-list-t">
              <h2 className="ui-h2" id="gm-postponed">
                Notes des points reportés
              </h2>
              <span className="gm-muted">Prises ici, avant que le point parte à un autre rassemblement.</span>
            </div>
          </header>
          <ul className="gm-points">
            {postponedNotes.map((note) => (
              <li key={note.id} className="gm-pt">
                <div className="gm-pt-b is-flat">
                  <div className="gm-postponed-h">
                    <strong>{note.title}</strong>
                    {note.target && (
                      <a className="gm-link" href={note.target.url}>
                        {note.target.label}
                      </a>
                    )}
                  </div>
                  {note.html && <RichTextView html={note.html} />}
                </div>
              </li>
            ))}
          </ul>
        </section>
      )}
    </div>
  )
}
