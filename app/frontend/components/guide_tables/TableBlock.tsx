// Un tableau d'une section du Guide (Michael 2026-12-17, maquette
// https://claude.ai/artifact/5VU9YN8rRzH6Wi31teo23U) : titre, description,
// Exporter / Importer / Plein écran, puis la grille. Colonnes typées et
// figées, menu de colonne, édition dans la cellule, sélection et suppression
// avec « Annuler », fiche d'une ligne avec ses commentaires.
//
// Chaque geste part tout de suite au serveur (JSON) ; la grille se met à jour
// sans attendre, puis reprend la réponse du serveur, qui fait foi.
import { useEffect, useMemo, useRef, useState } from 'react'

import { Avatar, Popover } from '../ui'
import { api } from './api'
import { CellView } from './CellView'
import { ColumnMenu, type ColumnAction } from './ColumnMenu'
import { NUMBER_WIDTH, PIN_ICON, TYPE, newColumn, seedOptions, stickyOffsets } from './columns'
import { plainText, resolvePage } from './format'
import { Glyph } from './Glyph'
import { ChoicePicker, LinkPick, PeoplePick } from './Pickers'
import { RowDrawer } from './RowDrawer'
import type { CellValue, Column, PersonValue, Row, Table, TableContext } from './types'

type Props = {
  table: Table
  context: TableContext
  wide: boolean
  onToggleWide: () => void
  onImport: (table: Table) => void
  onChange: (table: Table) => void
  onDelete: (table: Table) => void
  notify: (message: string, undo?: () => void) => void
}

const POP_TYPES = ['select', 'person', 'link']

export function TableBlock({ table: initial, context, wide, onToggleWide, onImport, onChange, onDelete, notify }: Props) {
  const [table, setTableState] = useState(initial)
  const current = useRef(initial)
  const setTable = (next: Table | ((previous: Table) => Table)) => {
    const value = typeof next === 'function' ? next(current.current) : next
    current.current = value
    setTableState(value)
  }
  useEffect(() => onChange(table), [table]) // eslint-disable-line react-hooks/exhaustive-deps

  const [sort, setSort] = useState<{ id: string; dir: 'asc' | 'desc' } | null>(null)
  const [selected, setSelected] = useState<Set<number>>(new Set())
  const [editing, setEditing] = useState<{ row: number; column: string } | null>(null)
  const [menu, setMenu] = useState<string | null>(null)
  const [drawer, setDrawer] = useState<number | null>(null)
  const [editingHead, setEditingHead] = useState(false)
  const [confirmDelete, setConfirmDelete] = useState(false)
  const { canWrite } = context
  const anchor = `tableau-${table.id}`

  const rows = useMemo(() => {
    if (!sort) return table.rows
    const column = table.columns.find((item) => item.id === sort.id)
    if (!column) return table.rows
    const text = (row: Row) => plainText(row.values[column.id], context.people, context.pages)
    return [...table.rows].sort((a, b) => {
      const [x, y] = [text(a), text(b)]
      if (!x !== !y) return x ? -1 : 1
      return (sort.dir === 'asc' ? 1 : -1) * x.localeCompare(y, 'fr', { numeric: true, sensitivity: 'base' })
    })
  }, [table.rows, table.columns, sort, context.people, context.pages])

  // --- Colonnes ------------------------------------------------------------
  const saveTable = async (changes: Partial<Pick<Table, 'columns' | 'frozenColumns' | 'title' | 'description'>>) => {
    const before = current.current
    setTable({ ...before, ...changes })
    const next = { ...before, ...changes }
    try {
      const fresh = await api<Table>(before.urls.update, 'PATCH', {
        title: next.title,
        description: next.description,
        columns: next.columns,
        frozen_columns: next.frozenColumns,
      })
      setTable(fresh)
    } catch (error) {
      setTable(before)
      notify((error as Error).message)
    }
  }

  const columnAction = (column: Column, action: ColumnAction) => {
    const { columns, frozenColumns } = current.current
    const index = columns.findIndex((item) => item.id === column.id)
    const replace = (changes: Partial<Column>) => columns.map((item) => (item.id === column.id ? { ...item, ...changes } : item))
    switch (action.kind) {
      case 'rename':
        return saveTable({ columns: replace({ name: action.name }) })
      case 'type': {
        const values = current.current.rows.map((row) => row.values[column.id]).filter((value): value is string => typeof value === 'string')
        const options = action.type === 'select' ? seedOptions(values, column.options) : column.options
        return saveTable({ columns: replace({ type: action.type, width: TYPE[action.type].width, options }) })
      }
      case 'insert': {
        const fresh = newColumn(`Colonne ${columns.length + 1}`)
        const at = action.side === 'left' ? index : index + 1
        const next = [...columns.slice(0, at), fresh, ...columns.slice(at)]
        setTimeout(() => setMenu(fresh.id), 0)
        return saveTable({ columns: next, frozenColumns: at < frozenColumns ? frozenColumns + 1 : frozenColumns })
      }
      case 'move': {
        const to = action.side === 'left' ? index - 1 : index + 1
        if (to < 0 || to >= columns.length) return
        const next = [...columns]
        ;[next[index], next[to]] = [next[to], next[index]]
        return saveTable({ columns: next })
      }
      case 'freeze':
        return saveTable({ frozenColumns: index + 1 })
      case 'unfreeze':
        return saveTable({ frozenColumns: 0 })
      case 'sort':
        return setSort({ id: column.id, dir: action.dir })
      case 'delete':
        if (sort?.id === column.id) setSort(null)
        return saveTable({
          columns: columns.filter((item) => item.id !== column.id),
          frozenColumns: index < frozenColumns ? frozenColumns - 1 : frozenColumns,
        })
    }
  }

  const addColumn = () => {
    const fresh = newColumn(`Colonne ${table.columns.length + 1}`)
    saveTable({ columns: [...current.current.columns, fresh] })
    setTimeout(() => setMenu(fresh.id), 0)
  }

  const addOption = (column: Column, label: string) => {
    const options = seedOptions([label], column.options)
    saveTable({ columns: current.current.columns.map((item) => (item.id === column.id ? { ...item, options } : item)) })
  }

  // --- Lignes --------------------------------------------------------------
  const putRow = (row: Row) => setTable((previous) => ({ ...previous, rows: previous.rows.map((item) => (item.id === row.id ? row : item)) }))

  const saveCell = async (row: Row, column: Column, value: CellValue) => {
    const optimistic = { ...row, values: { ...row.values, [column.id]: value } }
    putRow(optimistic)
    try {
      putRow(await api<Row>(`${table.urls.rows}/${row.id}`, 'PATCH', { values: { [column.id]: value ?? '' } }))
    } catch (error) {
      putRow(row)
      notify((error as Error).message)
    }
  }

  const addRow = async () => {
    try {
      const row = await api<Row>(table.urls.rows, 'POST', { values: {} })
      setTable((previous) => ({ ...previous, rows: [...previous.rows, row] }))
      setSort(null)
      setDrawer(row.id)
    } catch (error) {
      notify((error as Error).message)
    }
  }

  const restore = async (removed: Row[]) => {
    try {
      const { rows: back } = await api<{ rows: Row[] }>(table.urls.import, 'POST', {
        rows: removed.map((row) => ({ position: row.position, values: row.values })),
      })
      setTable((previous) => ({
        ...previous,
        rows: [...previous.rows, ...back].sort((a, b) => a.position - b.position || a.id - b.id),
      }))
    } catch (error) {
      notify((error as Error).message)
    }
  }

  const deleteRows = async (ids: number[]) => {
    const removed = current.current.rows.filter((row) => ids.includes(row.id))
    setTable((previous) => ({ ...previous, rows: previous.rows.filter((row) => !ids.includes(row.id)) }))
    setSelected(new Set())
    if (drawer && ids.includes(drawer)) setDrawer(null)
    try {
      await api(table.urls.destroyRows, 'POST', { ids })
      const label = removed.length > 1 ? `${removed.length} lignes supprimées.` : 'Ligne supprimée.'
      notify(label, () => restore(removed))
    } catch (error) {
      setTable((previous) => ({ ...previous, rows: [...previous.rows, ...removed].sort((a, b) => a.position - b.position) }))
      notify((error as Error).message)
    }
  }

  const toggle = (id: number) =>
    setSelected((previous) => {
      const next = new Set(previous)
      if (next.has(id)) next.delete(id)
      else next.add(id)
      return next
    })

  // --- Rendu ---------------------------------------------------------------
  const offsets = stickyOffsets(table.columns, table.frozenColumns)
  const width = NUMBER_WIDTH + table.columns.reduce((sum, column) => sum + column.width, 0) + (canWrite ? 52 : 0)
  const stick = (index: number) =>
    offsets[index] >= 0 ? { position: 'sticky' as const, left: offsets[index], zIndex: 1 } : undefined
  const lastFrozen = (index: number) => index === table.frozenColumns - 1
  const drawerRow = drawer ? (table.rows.find((row) => row.id === drawer) ?? null) : null

  return (
    <article id={anchor} className="gt-block" aria-labelledby={`${anchor}-t`}>
      <div className="gt-head">
        <div className="gt-head-t">
          <p className="ui-over">Tableau</p>
          {editingHead ? (
            <HeadForm
              table={table}
              onCancel={() => setEditingHead(false)}
              onSave={(title, description) => {
                setEditingHead(false)
                saveTable({ title, description })
              }}
            />
          ) : (
            <>
              <h2 id={`${anchor}-t`} className="gt-title">
                {table.title}
                {canWrite && (
                  <button type="button" className="gm-ib" aria-label="Renommer le tableau" onClick={() => setEditingHead(true)}>
                    <Glyph d="M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z" size={16} />
                  </button>
                )}
              </h2>
              {table.description && <p className="gt-desc">{table.description}</p>}
            </>
          )}
          {table.editor && (
            <p className="gt-meta">
              <Avatar person={table.editor} small />
              <span>
                <b>{table.editor.name}</b> · modifié le {table.editedOn}
              </span>
            </p>
          )}
        </div>
        <div className="gt-tools">
          <a className="ui-btn ui-btn-s gm-ghost" href={table.urls.export}>
            <Glyph d="M12 3v12M7 10l5 5 5-5M5 21h14" size={16} />
            Exporter
          </a>
          {canWrite && (
            <button type="button" className="ui-btn ui-btn-s" onClick={() => onImport(table)}>
              <Glyph d="M12 21V9M7 14l5-5 5 5M5 3h14" size={16} />
              Importer
            </button>
          )}
          <button type="button" className="ui-btn ui-btn-s gm-ghost" onClick={onToggleWide} aria-pressed={wide}>
            <Glyph d={wide ? 'M4 14h6v6M20 10h-6V4M14 10l7-7M3 21l7-7' : 'M15 3h6v6M9 21H3v-6M21 3l-7 7M3 21l7-7'} size={16} />
            {wide ? 'Réduire' : 'Plein écran'}
          </button>
          {canWrite &&
            (confirmDelete ? (
              <span className="gt-confirm-inline">
                Supprimer le tableau ?
                <button type="button" className="ui-btn ui-btn-s gt-btn-d" onClick={() => onDelete(table)}>
                  Supprimer
                </button>
                <button type="button" className="ui-btn ui-btn-s" onClick={() => setConfirmDelete(false)}>
                  Annuler
                </button>
              </span>
            ) : (
              <button type="button" className="gm-ib" aria-label="Supprimer le tableau" title="Supprimer le tableau" onClick={() => setConfirmDelete(true)}>
                <Glyph d="M3 6h18M8 6V4h8v2M19 6l-1 14H6L5 6" size={17} />
              </button>
            ))}
        </div>
      </div>

      {selected.size > 0 && (
        <div className="gt-selbar">
          {selected.size > 1 ? `${selected.size} lignes sélectionnées` : '1 ligne sélectionnée'}
          <span className="gt-grow" />
          <button type="button" className="ui-btn ui-btn-s gt-btn-d" onClick={() => deleteRows([...selected])}>
            Supprimer
          </button>
          <button type="button" className="ui-btn ui-btn-s" onClick={() => setSelected(new Set())}>
            Annuler
          </button>
        </div>
      )}

      <div className="gt-card">
        <div className="gt-scroll">
          <table className="gt-tb" style={{ width }}>
            <colgroup>
              <col style={{ width: NUMBER_WIDTH }} />
              {table.columns.map((column) => (
                <col key={column.id} style={{ width: column.width }} />
              ))}
              {canWrite && <col style={{ width: 52 }} />}
            </colgroup>
            <thead>
              <tr>
                <th scope="col" className="gt-num">
                  <span className="gt-hash">#</span>
                </th>
                {table.columns.map((column, index) => (
                  <HeaderCell
                    key={column.id}
                    column={column}
                    index={index}
                    table={table}
                    style={stick(index)}
                    lastFrozen={lastFrozen(index)}
                    sorted={sort?.id === column.id ? sort.dir : null}
                    open={menu === column.id}
                    canWrite={canWrite}
                    onOpen={() => setMenu(menu === column.id ? null : column.id)}
                    onClose={() => setMenu(null)}
                    onAction={(action) => columnAction(column, action)}
                  />
                ))}
                {canWrite && (
                  <th scope="col">
                    <button type="button" className="gt-hd gt-hd-add" onClick={addColumn} aria-label="Ajouter une colonne" title="Ajouter une colonne">
                      <Glyph d="M12 5v14M5 12h14" size={16} />
                    </button>
                  </th>
                )}
              </tr>
            </thead>
            <tbody>
              {rows.map((row, rowIndex) => (
                <tr key={row.id}>
                  <th scope="row" className="gt-num">
                    <span className="gt-num-in">
                      {canWrite && (
                        <input
                          type="checkbox"
                          checked={selected.has(row.id)}
                          onChange={() => toggle(row.id)}
                          aria-label={`Sélectionner la ligne ${rowIndex + 1}`}
                        />
                      )}
                      <button type="button" className="gt-ro" onClick={() => setDrawer(row.id)} aria-label={`Ouvrir la ligne ${rowIndex + 1}`} title="Ouvrir la ligne">
                        {rowIndex + 1}
                        <Glyph d="M15 3h6v6M9 21H3v-6M21 3l-7 7M3 21l7-7" size={12} strokeWidth={2.4} />
                        {row.comments.length > 0 && <span className="gt-ro-c">{row.comments.length}</span>}
                      </button>
                    </span>
                  </th>
                  {table.columns.map((column, index) => (
                    <Cell
                      key={column.id}
                      row={row}
                      column={column}
                      context={context}
                      style={stick(index)}
                      lastFrozen={lastFrozen(index)}
                      editing={editing?.row === row.id && editing.column === column.id}
                      onEdit={() => setEditing({ row: row.id, column: column.id })}
                      onStop={() => setEditing(null)}
                      onSave={(value) => saveCell(row, column, value)}
                      onAddOption={(label) => {
                        addOption(column, label)
                        saveCell(row, column, label)
                      }}
                      onCreatePage={async (title) => {
                        const page = await context.createPage(title)
                        if (page) saveCell(row, column, `guide:${page.id}`)
                      }}
                    />
                  ))}
                  {canWrite && <td />}
                </tr>
              ))}
            </tbody>
          </table>
          {table.rows.length === 0 && <p className="gt-empty">Ce tableau n’a pas encore de ligne.</p>}
        </div>
        <div className="gt-foot">
          {canWrite ? (
            <button type="button" className="ui-btn ui-btn-s gm-ghost" onClick={addRow}>
              <Glyph d="M12 5v14M5 12h14" size={16} />
              Ajouter une ligne
            </button>
          ) : (
            <span />
          )}
          <span className="gt-count">
            {table.rows.length} ligne{table.rows.length > 1 ? 's' : ''} · {table.columns.length} colonne{table.columns.length > 1 ? 's' : ''}
            {sort && (
              <>
                {' · '}
                <button type="button" className="gt-link" onClick={() => setSort(null)}>
                  retirer le tri
                </button>
              </>
            )}
          </span>
        </div>
      </div>

      {drawerRow && (
        <RowDrawer
          table={table}
          row={drawerRow}
          rows={rows}
          context={context}
          onNavigate={setDrawer}
          onClose={() => setDrawer(null)}
          onSave={(column, value) => saveCell(drawerRow, column, value)}
          onAddOption={(column, label) => {
            addOption(column, label)
            saveCell(drawerRow, column, label)
          }}
          onDelete={() => deleteRows([drawerRow.id])}
          onCommented={(comment) => putRow({ ...drawerRow, comments: [...drawerRow.comments, comment] })}
          notify={notify}
        />
      )}
    </article>
  )
}

function HeadForm({ table, onSave, onCancel }: { table: Table; onSave: (title: string, description: string) => void; onCancel: () => void }) {
  const [title, setTitle] = useState(table.title)
  const [description, setDescription] = useState(table.description)
  return (
    <form
      className="gt-headform"
      onSubmit={(event) => {
        event.preventDefault()
        if (title.trim()) onSave(title.trim(), description.trim())
      }}
    >
      <input className="ui-input gt-title-in" value={title} autoFocus aria-label="Titre du tableau" onChange={(event) => setTitle(event.target.value)} />
      <textarea
        className="ui-input gt-desc-in"
        value={description}
        placeholder="Une description, si elle aide (facultative)"
        aria-label="Description du tableau"
        onChange={(event) => setDescription(event.target.value)}
      />
      <div className="gt-headform-b">
        <button type="submit" className="ui-btn ui-btn-p ui-btn-s">
          Enregistrer
        </button>
        <button type="button" className="ui-btn ui-btn-s" onClick={onCancel}>
          Annuler
        </button>
      </div>
    </form>
  )
}

function HeaderCell({
  column,
  index,
  table,
  style,
  lastFrozen,
  sorted,
  open,
  canWrite,
  onOpen,
  onClose,
  onAction,
}: {
  column: Column
  index: number
  table: Table
  style?: React.CSSProperties
  lastFrozen: boolean
  sorted: 'asc' | 'desc' | null
  open: boolean
  canWrite: boolean
  onOpen: () => void
  onClose: () => void
  onAction: (action: ColumnAction) => void
}) {
  const button = useRef<HTMLButtonElement>(null)
  const frozen = index < table.frozenColumns
  const filled = table.rows.filter((row) => {
    const value = row.values[column.id]
    return Array.isArray(value) ? value.length > 0 : Boolean(value)
  }).length
  const inner = (
    <>
      <Glyph d={TYPE[column.type].icon} />
      <span className="gt-tx gt-grow">{column.name}</span>
      {sorted && <span className="gt-sort">{sorted === 'asc' ? 'A→Z' : 'Z→A'}</span>}
      {frozen && (
        <span role="img" aria-label="Colonne figée" className="gt-pin">
          <Glyph d={PIN_ICON} size={13} />
        </span>
      )}
    </>
  )
  return (
    <th scope="col" style={style ? { ...style, zIndex: 3 } : undefined} className={lastFrozen ? 'is-last-frozen' : undefined}>
      {canWrite ? (
        <button ref={button} type="button" className="gt-hd" onClick={onOpen} aria-expanded={open} title={TYPE[column.type].label}>
          {inner}
          <Glyph d="M6 9l6 6 6-6" size={14} />
        </button>
      ) : (
        <span className="gt-hd" title={TYPE[column.type].label}>
          {inner}
        </span>
      )}
      {open && (
        <ColumnMenu
          anchor={button}
          column={column}
          index={index}
          count={table.columns.length}
          frozen={table.frozenColumns}
          filled={filled}
          onAction={onAction}
          onClose={onClose}
        />
      )}
    </th>
  )
}

function Cell({
  row,
  column,
  context,
  style,
  lastFrozen,
  editing,
  onEdit,
  onStop,
  onSave,
  onAddOption,
  onCreatePage,
}: {
  row: Row
  column: Column
  context: TableContext
  style?: React.CSSProperties
  lastFrozen: boolean
  editing: boolean
  onEdit: () => void
  onStop: () => void
  onSave: (value: CellValue) => void
  onAddOption: (label: string) => void
  onCreatePage: (title: string) => void
}) {
  const value = row.values[column.id]
  const button = useRef<HTMLButtonElement>(null)
  const [draft, setDraft] = useState('')
  const classes = [editing ? 'is-on' : '', lastFrozen ? 'is-last-frozen' : ''].filter(Boolean).join(' ') || undefined
  const page = column.type === 'link' ? resolvePage(value, context.pages) : null
  const label = `${column.name}, ligne ${row.position}`

  if (!context.canWrite) {
    return (
      <td style={style} className={classes}>
        <span className="gt-cell" title={typeof value === 'string' ? value : undefined}>
          {page ? (
            <a href={page.url} className="gt-cell-a">
              <CellView column={column} value={value} context={context} />
            </a>
          ) : (
            <CellView column={column} value={value} context={context} />
          )}
        </span>
      </td>
    )
  }

  const textEditing = editing && !POP_TYPES.includes(column.type)
  const commit = () => {
    if (draft !== (typeof value === 'string' ? value : '')) onSave(draft)
    onStop()
  }

  return (
    <td style={style} className={classes}>
      {textEditing ? (
        <input
          className="gt-ced"
          value={draft}
          autoFocus
          aria-label={label}
          type={column.type === 'email' ? 'email' : column.type === 'phone' ? 'tel' : 'text'}
          inputMode={column.type === 'money' ? 'decimal' : undefined}
          onChange={(event) => setDraft(event.target.value)}
          onBlur={commit}
          onKeyDown={(event) => {
            if (event.key === 'Enter') {
              event.preventDefault()
              commit()
            } else if (event.key === 'Escape') {
              event.preventDefault()
              onStop()
            }
          }}
        />
      ) : (
        <button
          ref={button}
          type="button"
          className="gt-cell"
          aria-label={label}
          title={typeof value === 'string' && value.length > 24 ? value : undefined}
          onClick={() => {
            setDraft(typeof value === 'string' ? value : '')
            onEdit()
          }}
        >
          <CellView column={column} value={value} context={context} />
        </button>
      )}
      {editing && column.type === 'select' && (
        <Popover anchor={button} onClose={onStop} width={260} label={label}>
          <ChoicePicker
            options={column.options}
            value={typeof value === 'string' ? value : ''}
            onPick={(choice) => {
              onSave(choice === value ? '' : choice)
              onStop()
            }}
            onAddOption={(choice) => {
              onAddOption(choice)
              onStop()
            }}
            onClear={() => {
              onSave('')
              onStop()
            }}
          />
        </Popover>
      )}
      {editing && column.type === 'person' && (
        <Popover anchor={button} onClose={onStop} width={260} label={label}>
          <PeoplePick
            people={context.people}
            value={Array.isArray(value) ? value : []}
            onToggle={(person: PersonValue) => {
              const list = Array.isArray(value) ? value : []
              onSave(list.includes(person) ? list.filter((item) => item !== person) : [...list, person])
            }}
            onDone={onStop}
          />
        </Popover>
      )}
      {editing && column.type === 'link' && (
        <Popover anchor={button} onClose={onStop} width={340} label={label}>
          {page && (
            <a className="gt-opt gt-opt-strong" href={page.url}>
              Ouvrir « {page.title} »
            </a>
          )}
          <LinkPick
            pages={context.pages}
            canCreate={context.canWrite}
            onPick={(link) => {
              onSave(link)
              onStop()
            }}
            onCreate={(title) => {
              onCreatePage(title)
              onStop()
            }}
            onClear={() => {
              onSave('')
              onStop()
            }}
          />
        </Popover>
      )}
    </td>
  )
}
