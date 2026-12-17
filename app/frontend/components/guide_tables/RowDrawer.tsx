// La fiche d'une ligne (Michael 2026-12-17) : tous ses champs l'un sous
// l'autre, modifiables, la ligne précédente / suivante, et les commentaires.
import { useEffect, useState } from 'react'

import { Avatar } from '../ui'
import { api } from './api'
import { BOOK_ICON, TYPE } from './columns'
import { isUrl, resolvePage } from './format'
import { Glyph } from './Glyph'
import { LinkPick, PeoplePick } from './Pickers'
import type { CellValue, Column, Comment, PersonValue, Row, Table, TableContext } from './types'

type Props = {
  table: Table
  row: Row
  rows: Row[]
  context: TableContext
  onNavigate: (id: number) => void
  onClose: () => void
  onSave: (column: Column, value: CellValue) => void
  onAddOption: (column: Column, label: string) => void
  onDelete: () => void
  onCommented: (comment: Comment) => void
  notify: (message: string) => void
}

export function RowDrawer({ table, row, rows, context, onNavigate, onClose, onSave, onAddOption, onDelete, onCommented, notify }: Props) {
  const index = rows.findIndex((item) => item.id === row.id)
  const previous = rows[index - 1]
  const next = rows[index + 1]
  const first = table.columns[0]
  const heading = first && typeof row.values[first.id] === 'string' ? String(row.values[first.id]) : `Ligne ${index + 1}`

  useEffect(() => {
    const keys = (event: KeyboardEvent) => {
      if (event.key === 'Escape' && !document.querySelector('.ui-pop')) onClose()
    }
    document.addEventListener('keydown', keys)
    return () => document.removeEventListener('keydown', keys)
  }, [onClose])

  return (
    <>
      <button type="button" className="gt-scrim" aria-label="Fermer la fiche" onClick={onClose} />
      <aside className="gt-drawer" role="dialog" aria-modal="true" aria-labelledby="gt-fiche-t">
        <div className="gt-drawer-bar">
          <span className="gt-drawer-pos">
            Ligne {index + 1} sur {rows.length}
          </span>
          <button type="button" className="gm-ib" aria-label="Ligne précédente" disabled={!previous} onClick={() => previous && onNavigate(previous.id)}>
            <Glyph d="M18 15l-6-6-6 6" size={18} />
          </button>
          <button type="button" className="gm-ib" aria-label="Ligne suivante" disabled={!next} onClick={() => next && onNavigate(next.id)}>
            <Glyph d="M6 9l6 6 6-6" size={18} />
          </button>
          <button type="button" className="gm-ib" aria-label="Fermer" onClick={onClose}>
            <Glyph d="M6 6l12 12M18 6L6 18" size={18} />
          </button>
        </div>
        <div className="gt-drawer-body" key={row.id}>
          <div className="gt-drawer-h">
            <p className="ui-muted ui-small">{table.title}</p>
            <h2 id="gt-fiche-t" className="gt-drawer-t">
              {heading}
            </h2>
          </div>
          {table.columns.map((column) => (
            <Field
              key={column.id}
              column={column}
              value={row.values[column.id]}
              context={context}
              onSave={(value) => onSave(column, value)}
              onAddOption={(label) => onAddOption(column, label)}
            />
          ))}
          <Comments row={row} table={table} canWrite={context.canWrite} onCommented={onCommented} notify={notify} />
          {context.canWrite && (
            <button type="button" className="gt-link gt-link-danger" onClick={onDelete}>
              Supprimer cette ligne
            </button>
          )}
        </div>
      </aside>
    </>
  )
}

function Field({
  column,
  value,
  context,
  onSave,
  onAddOption,
}: {
  column: Column
  value: CellValue
  context: TableContext
  onSave: (value: CellValue) => void
  onAddOption: (label: string) => void
}) {
  const text = typeof value === 'string' ? value : ''
  const [draft, setDraft] = useState(text)
  const [adding, setAdding] = useState('')
  useEffect(() => setDraft(text), [text])
  const readOnly = !context.canWrite
  const label = (
    <span className="gt-fl-l">
      <Glyph d={TYPE[column.type].icon} size={14} />
      {column.name}
    </span>
  )
  const commit = () => {
    if (draft !== text) onSave(draft)
  }

  if (column.type === 'select') {
    return (
      <div className="gt-fl">
        {label}
        <div className="gt-fchips">
          {column.options.map((option) => (
            <button
              key={option.label}
              type="button"
              className={`gt-fchip gt-t-${option.tint}`}
              aria-pressed={option.label === text}
              disabled={readOnly}
              onClick={() => onSave(option.label === text ? '' : option.label)}
            >
              {option.label}
            </button>
          ))}
          {!readOnly && (
            <input
              className="ui-input gt-inp-s gt-fchip-in"
              placeholder="Autre option, puis Entrée"
              value={adding}
              aria-label={`Nouvelle option pour ${column.name}`}
              onChange={(event) => setAdding(event.target.value)}
              onKeyDown={(event) => {
                if (event.key === 'Enter' && adding.trim()) {
                  event.preventDefault()
                  onAddOption(adding.trim())
                  setAdding('')
                }
              }}
            />
          )}
        </div>
      </div>
    )
  }

  if (column.type === 'person') {
    const list = Array.isArray(value) ? value : []
    return (
      <div className="gt-fl">
        {label}
        {readOnly ? (
          <PeopleList value={list} context={context} />
        ) : (
          <div className="gt-fbox">
            <PeoplePick
              autoFocus={false}
              people={context.people}
              value={list}
              onToggle={(person: PersonValue) =>
                onSave(list.includes(person) ? list.filter((item) => item !== person) : [...list, person])
              }
            />
          </div>
        )}
      </div>
    )
  }

  if (column.type === 'link') {
    const page = resolvePage(text, context.pages)
    return (
      <div className="gt-fl">
        {label}
        {page ? (
          <div className="gt-flink">
            <span className={`gt-gl${page.empty ? ' is-empty' : ''}`}>
              <Glyph d={BOOK_ICON} size={14} strokeWidth={2.2} />
              {page.title}
            </span>
            <span className="gt-sub gt-grow">{page.empty ? 'À écrire' : page.section}</span>
            <a href={page.url} className="gt-link">
              Ouvrir
            </a>
            {!readOnly && (
              <button type="button" className="gm-ib" aria-label="Retirer le lien" onClick={() => onSave('')}>
                <Glyph d="M6 6l12 12M18 6L6 18" size={15} />
              </button>
            )}
          </div>
        ) : text ? (
          <div className="gt-flink">
            {isUrl(text) ? (
              <a href={text} target="_blank" rel="noreferrer" className="gt-tx gt-grow">
                {text}
              </a>
            ) : (
              <span className="gt-tx gt-grow">{text}</span>
            )}
            {!readOnly && (
              <button type="button" className="gm-ib" aria-label="Retirer le lien" onClick={() => onSave('')}>
                <Glyph d="M6 6l12 12M18 6L6 18" size={15} />
              </button>
            )}
          </div>
        ) : readOnly ? (
          <span className="ui-muted ui-small">—</span>
        ) : (
          <div className="gt-fbox">
            <LinkPick
              autoFocus={false}
              pages={context.pages}
              canCreate
              onPick={(link) => onSave(link)}
              onCreate={async (title) => {
                const created = await context.createPage(title)
                if (created) onSave(`guide:${created.id}`)
              }}
            />
          </div>
        )}
      </div>
    )
  }

  if (readOnly) {
    return (
      <div className="gt-fl">
        {label}
        <p className="gt-fread">{text || '—'}</p>
      </div>
    )
  }

  const inputType = column.type === 'email' ? 'email' : column.type === 'phone' ? 'tel' : 'text'
  return (
    <div className="gt-fl">
      <label className="gt-fl-l" htmlFor={`gt-f-${column.id}`}>
        <Glyph d={TYPE[column.type].icon} size={14} />
        {column.name}
      </label>
      {column.type === 'long' ? (
        <textarea id={`gt-f-${column.id}`} className="ui-input gt-tarea" value={draft} onChange={(event) => setDraft(event.target.value)} onBlur={commit} />
      ) : (
        <input
          id={`gt-f-${column.id}`}
          className="ui-input"
          type={inputType}
          inputMode={column.type === 'money' ? 'decimal' : undefined}
          value={draft}
          onChange={(event) => setDraft(event.target.value)}
          onBlur={commit}
          onKeyDown={(event) => {
            if (event.key === 'Enter') {
              event.preventDefault()
              commit()
            }
          }}
        />
      )}
    </div>
  )
}

function PeopleList({ value, context }: { value: PersonValue[]; context: TableContext }) {
  if (value.length === 0) return <span className="ui-muted ui-small">—</span>
  return (
    <span className="gt-people">
      {value.map((item) => {
        const person = typeof item === 'number' ? context.people.find((candidate) => candidate.id === item) : null
        return (
          <span key={String(item)} className="gt-pp">
            {person && <Avatar person={person} small />}
            {person?.name ?? String(item)}
          </span>
        )
      })}
    </span>
  )
}

function Comments({
  row,
  table,
  canWrite,
  onCommented,
  notify,
}: {
  row: Row
  table: Table
  canWrite: boolean
  onCommented: (comment: Comment) => void
  notify: (message: string) => void
}) {
  const [body, setBody] = useState('')
  const [sending, setSending] = useState(false)
  const send = async () => {
    if (!body.trim()) return
    setSending(true)
    try {
      onCommented(await api<Comment>(`${table.urls.rows}/${row.id}/comment`, 'POST', { body }))
      setBody('')
    } catch (error) {
      notify((error as Error).message)
    } finally {
      setSending(false)
    }
  }
  return (
    <section className="gt-comments" aria-label="Commentaires">
      <h3 className="gt-comments-t">Commentaires{row.comments.length > 0 ? ` · ${row.comments.length}` : ''}</h3>
      {row.comments.length === 0 && <p className="ui-muted ui-small">Pas encore de commentaire sur cette ligne.</p>}
      {row.comments.map((comment) => (
        <div key={comment.id} className="gt-comment">
          <Avatar person={comment.author} small />
          <div className="gt-comment-b">
            <p className="gt-comment-h">
              <b>{comment.author.name}</b> <span className="ui-muted">· {comment.at}</span>
            </p>
            <p className="gt-comment-t">{comment.body}</p>
          </div>
        </div>
      ))}
      {canWrite && (
        <div className="gt-comment-new">
          <textarea
            className="ui-input gt-tarea"
            placeholder="Une précision, une question pour le collectif…"
            value={body}
            aria-label="Nouveau commentaire"
            onChange={(event) => setBody(event.target.value)}
          />
          <button type="button" className="ui-btn ui-btn-p ui-btn-s" disabled={sending || !body.trim()} onClick={send}>
            Commenter
          </button>
        </div>
      )}
    </section>
  )
}
