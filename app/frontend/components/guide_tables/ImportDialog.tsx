// Importer un fichier Excel, LibreOffice ou CSV (Michael 2026-12-17) : le
// serveur lit le fichier, la page propose la ligne des titres, la
// description et le type de chaque colonne ; l'humain corrige, puis choisit
// un nouveau tableau ou un tableau existant de la section.
import { useMemo, useRef, useState } from 'react'

import { fold } from '../../utils/fold'
import { Popover } from '../ui'
import { api } from './api'
import { COLUMN_TYPES, TYPE } from './columns'
import { analyseSheet, buildImport, guessHeaderRow } from './detect'
import { Dialog } from './Dialog'
import { Glyph } from './Glyph'
import type { Column, ColumnType, Person, Row, Table } from './types'

type Preview = { filename: string; title: string; sheets: { name: string; rows: string[][] }[] }

type Props = {
  tables: Table[]
  target: Table | null
  people: Person[]
  urls: { preview: string; createTable: string }
  onClose: () => void
  onCreated: (table: Table) => void
  onReplaced: (table: Table) => void
}

export function ImportDialog({ tables, target, people, urls, onClose, onCreated, onReplaced }: Props) {
  const [preview, setPreview] = useState<Preview | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)
  const [over, setOver] = useState(false)
  const input = useRef<HTMLInputElement>(null)

  const read = async (file: File | undefined) => {
    if (!file) return
    setError(null)
    setBusy(true)
    const form = new FormData()
    form.append('file', file)
    try {
      setPreview(await api<Preview>(urls.preview, 'POST', form))
    } catch (failure) {
      setError((failure as Error).message)
    } finally {
      setBusy(false)
    }
  }

  return (
    <Dialog title={target ? `Importer dans « ${target.title} »` : 'Importer un fichier'} onClose={onClose} wide={Boolean(preview)}>
      {preview ? (
        <PreviewStep
          preview={preview}
          tables={tables}
          initialTarget={target}
          people={people}
          urls={urls}
          onBack={() => setPreview(null)}
          onCreated={onCreated}
          onReplaced={onReplaced}
        />
      ) : (
        <div className="gt-modal-b">
          <label
            className={`gt-drop${over ? ' is-over' : ''}`}
            onDragOver={(event) => {
              event.preventDefault()
              setOver(true)
            }}
            onDragLeave={() => setOver(false)}
            onDrop={(event) => {
              event.preventDefault()
              setOver(false)
              read(event.dataTransfer.files[0])
            }}
          >
            <Glyph d="M12 21V9M7 14l5-5 5 5M5 3h14" size={28} />
            <b>{busy ? 'Lecture du fichier…' : 'Glisse ton fichier ici'}</b>
            <span className="ui-muted ui-small">Excel (.xlsx), LibreOffice (.ods) ou CSV, 10 Mo au plus</span>
            <span className="ui-btn ui-btn-s">Choisir un fichier</span>
            <input
              ref={input}
              type="file"
              className="ui-sr"
              accept=".xlsx,.xlsm,.ods,.csv,.tsv,.txt"
              onChange={(event) => read(event.target.files?.[0])}
            />
          </label>
          {error && (
            <p className="gt-error" role="alert">
              {error}
            </p>
          )}
        </div>
      )}
    </Dialog>
  )
}

function PreviewStep({
  preview,
  tables,
  initialTarget,
  people,
  urls,
  onBack,
  onCreated,
  onReplaced,
}: {
  preview: Preview
  tables: Table[]
  initialTarget: Table | null
  people: Person[]
  urls: Props['urls']
  onBack: () => void
  onCreated: (table: Table) => void
  onReplaced: (table: Table) => void
}) {
  const [sheetIndex, setSheetIndex] = useState(0)
  const rows = preview.sheets[sheetIndex].rows
  const [header, setHeader] = useState(() => guessHeaderRow(rows))
  const firstNames = useMemo(() => new Set(people.map((person) => fold(person.name.split(/\s+/)[0] ?? ''))), [people])
  const analysis = useMemo(() => analyseSheet(rows, header, firstNames), [rows, header, firstNames])
  const [choices, setChoices] = useState<Record<string, { keep: boolean; type: ColumnType }>>({})
  const choice = (index: number) => choices[`${sheetIndex}-${header}-${index}`] ?? { keep: true, type: analysis.columns[index].type }
  const setChoice = (index: number, change: Partial<{ keep: boolean; type: ColumnType }>) =>
    setChoices((previous) => ({ ...previous, [`${sheetIndex}-${header}-${index}`]: { ...choice(index), ...change } }))
  const [destination, setDestination] = useState<number | 'new'>(initialTarget?.id ?? 'new')
  const [title, setTitle] = useState(preview.title)
  const [description, setDescription] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const kept = analysis.columns.filter((column) => choice(column.index).keep)
  const target = destination === 'new' ? null : (tables.find((table) => table.id === destination) ?? null)

  const run = async () => {
    setBusy(true)
    setError(null)
    const built = buildImport(
      analysis,
      analysis.columns.map((column) => ({ index: column.index, ...choice(column.index) })),
      target?.columns,
    )
    try {
      if (!target) {
        onCreated(
          await api<Table>(urls.createTable, 'POST', {
            title: title.trim() || preview.title,
            description: description ?? analysis.description,
            columns: built.columns,
            frozen_columns: 0,
            rows: built.rows,
          }),
        )
      } else {
        const fresh = built.columns.filter((column) => !target.columns.some((existing) => existing.id === column.id))
        let table = target
        if (fresh.length > 0) {
          table = await api<Table>(target.urls.update, 'PATCH', {
            title: target.title,
            description: target.description,
            columns: [...target.columns, ...fresh] as Column[],
            frozen_columns: target.frozenColumns,
          })
        }
        const { rows: added } = await api<{ rows: Row[] }>(table.urls.import, 'POST', { rows: built.rows })
        onReplaced({ ...table, rows: [...table.rows, ...added] })
      }
    } catch (failure) {
      setError((failure as Error).message)
      setBusy(false)
    }
  }

  const dataCount = analysis.data.length
  return (
    <>
      <div className="gt-modal-b gt-preview">
        <p className="gt-file">
          <Glyph d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8zM14 2v6h6" size={16} />
          <b>{preview.filename}</b>
          <button type="button" className="gt-link" onClick={onBack}>
            Choisir un autre fichier
          </button>
        </p>

        {preview.sheets.length > 1 && (
          <div className="gt-step">
            <span className="gt-step-l">Feuille</span>
            <div className="gt-pills">
              {preview.sheets.map((sheet, index) => (
                <button
                  key={sheet.name}
                  type="button"
                  className="gt-fchip"
                  aria-pressed={index === sheetIndex}
                  onClick={() => {
                    setSheetIndex(index)
                    setHeader(guessHeaderRow(preview.sheets[index].rows))
                  }}
                >
                  {sheet.name}
                </button>
              ))}
            </div>
          </div>
        )}

        <div className="gt-step">
          <span className="gt-step-l">Ligne des titres</span>
          <div className="gt-stepper">
            <button type="button" className="gm-ib" aria-label="Ligne précédente" disabled={header === 0} onClick={() => setHeader(header - 1)}>
              −
            </button>
            <b>Ligne {header + 1}</b>
            <button
              type="button"
              className="gm-ib"
              aria-label="Ligne suivante"
              disabled={header >= rows.length - 1}
              onClick={() => setHeader(header + 1)}
            >
              +
            </button>
            <span className="ui-muted ui-small gt-tx">{(rows[header] ?? []).filter(Boolean).slice(0, 4).join(' · ')}</span>
          </div>
        </div>

        {analysis.description && destination === 'new' && (
          <div className="gt-step">
            <span className="gt-step-l">Au-dessus des titres : la description du tableau</span>
            <textarea
              className="ui-input gt-tarea"
              value={description ?? analysis.description}
              aria-label="Description du tableau"
              onChange={(event) => setDescription(event.target.value)}
            />
          </div>
        )}

        <div className="gt-step">
          <span className="gt-step-l">
            Colonnes · {kept.length} sur {analysis.columns.length}
          </span>
          <ul className="gt-icols">
            {analysis.columns.map((column) => (
              <ImportColumnRow
                key={`${sheetIndex}-${header}-${column.index}`}
                name={column.name}
                sample={column.values.filter(Boolean).slice(0, 3).join(' · ')}
                keep={choice(column.index).keep}
                type={choice(column.index).type}
                matched={target ? target.columns.some((existing) => fold(existing.name) === fold(column.name)) : null}
                onKeep={(keep) => setChoice(column.index, { keep })}
                onType={(type) => setChoice(column.index, { type })}
              />
            ))}
          </ul>
        </div>

        <div className="gt-step">
          <span className="gt-step-l">Où ranger ces lignes ?</span>
          <div className="gt-pills">
            <button type="button" className="gt-fchip" aria-pressed={destination === 'new'} onClick={() => setDestination('new')}>
              Un nouveau tableau
            </button>
            {tables.map((table) => (
              <button key={table.id} type="button" className="gt-fchip" aria-pressed={destination === table.id} onClick={() => setDestination(table.id)}>
                À la suite de « {table.title} »
              </button>
            ))}
          </div>
          {destination === 'new' ? (
            <input className="ui-input" value={title} aria-label="Titre du nouveau tableau" onChange={(event) => setTitle(event.target.value)} />
          ) : (
            <p className="ui-muted ui-small">
              Une colonne au même nom reprend la colonne existante ; les autres s’ajoutent à droite.
            </p>
          )}
        </div>
        {error && (
          <p className="gt-error" role="alert">
            {error}
          </p>
        )}
      </div>
      <div className="gt-modal-f">
        <span className="ui-muted ui-small">
          {dataCount} ligne{dataCount > 1 ? 's' : ''} sous les titres
        </span>
        <button type="button" className="ui-btn ui-btn-p" disabled={busy || kept.length === 0 || dataCount === 0} onClick={run}>
          {busy ? 'Import…' : `Importer ${dataCount} ligne${dataCount > 1 ? 's' : ''}`}
        </button>
      </div>
    </>
  )
}

function ImportColumnRow({
  name,
  sample,
  keep,
  type,
  matched,
  onKeep,
  onType,
}: {
  name: string
  sample: string
  keep: boolean
  type: ColumnType
  matched: boolean | null
  onKeep: (keep: boolean) => void
  onType: (type: ColumnType) => void
}) {
  const [open, setOpen] = useState(false)
  const button = useRef<HTMLButtonElement>(null)
  return (
    <li className={`gt-icol${keep ? '' : ' is-off'}`}>
      <label className="gt-icol-n">
        <input type="checkbox" checked={keep} onChange={(event) => onKeep(event.target.checked)} />
        <span className="gt-col">
          <b className="gt-tx">{name}</b>
          <span className="gt-sub gt-tx">{sample || 'vide'}</span>
        </span>
      </label>
      {matched !== null && <span className="gt-sub">{matched ? 'colonne existante' : 'nouvelle colonne'}</span>}
      <button ref={button} type="button" className="gt-typebtn" disabled={!keep || matched === true} onClick={() => setOpen(!open)} aria-expanded={open}>
        <Glyph d={TYPE[type].icon} />
        {TYPE[type].label}
        <Glyph d="M6 9l6 6 6-6" size={14} />
      </button>
      {open && (
        <Popover anchor={button} onClose={() => setOpen(false)} width={260} label={`Type de ${name}`}>
          <div className="gt-lbl">Type</div>
          {COLUMN_TYPES.map((item) => (
            <button
              key={item.id}
              type="button"
              className="gt-opt"
              aria-pressed={item.id === type}
              onClick={() => {
                onType(item.id)
                setOpen(false)
              }}
            >
              <Glyph d={item.icon} />
              {item.label}
            </button>
          ))}
        </Popover>
      )}
    </li>
  )
}
