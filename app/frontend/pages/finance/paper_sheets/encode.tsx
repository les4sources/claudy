// L'ENCODAGE d'une fiche papier : la forme du tableur, un produit par ligne, un
// compte par colonne. Rendu par `Finance::PaperSheetsController#encode`.
//
// On recopie une fiche à la fois, donc un compte à la fois, de haut en bas : Tab
// et Entrée descendent la colonne (Maj + Tab remonte).
import { Head } from '@inertiajs/react'
import { memo, useCallback, useEffect, useMemo, useState, type FormEvent, type KeyboardEvent } from 'react'

import { cellKey, cellsPayload, columnTotals, isUnreadableCell, type CellValues, type SheetCell, type SheetItem } from '../../../components/accounts/encoding'
import { SheetPhoto, type Photo } from '../../../components/accounts/SheetPhoto'
import { Button, ChoiceField, Disclosure, Empty, Money, Notice, PageHeader, UnsavedGuard } from '../../../components/ui'
import { sendVisit } from '../../../utils/visits'

type Account = { id: number; name: string; code: string }

export type Props = {
  title: string
  channel: string
  notes: string | null
  photo: Photo | null
  entryMode: string
  accounts: Account[]
  items: SheetItem[]
  cells: SheetCell[]
  urls: { index: string; edit: string; save: string; catalog: string }
}

const MODES = [
  { value: 'quantity', label: 'Des quantités' },
  { value: 'amount', label: 'Des montants' },
]

const valuesOf = (cells: SheetCell[]): CellValues => Object.fromEntries(cells.map((cell) => [cellKey(cell.accountId, cell.itemId), cell.value]))

export default function Encode({ title, channel, notes, photo, entryMode, accounts, items, cells, urls }: Props) {
  const [mode, setMode] = useState(entryMode)
  const [values, setValues] = useState(() => valuesOf(cells))
  const [dirty, setDirty] = useState(false)
  const [busy, setBusy] = useState(false)
  // Après l'enregistrement, la grille repart de ce que Rails a gardé.
  useEffect(() => {
    setValues(valuesOf(cells))
    setMode(entryMode)
    setDirty(false)
  }, [cells, entryMode])

  const locked = useMemo(() => new Set(cells.filter((cell) => cell.locked).map((cell) => cellKey(cell.accountId, cell.itemId))), [cells])
  const totals = useMemo(() => columnTotals(values, items, mode), [values, items, mode])
  const grand = accounts.reduce((sum, account) => sum + (totals[account.id] ?? 0), 0)
  const unreadable = Object.values(values).filter(isUnreadableCell).length
  const change = useCallback((key: string, value: string) => {
    setValues((before) => ({ ...before, [key]: value }))
    setDirty(true)
  }, [])

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    if (busy || unreadable > 0) return
    setBusy(true)
    try {
      await sendVisit('post', urls.save, { entry_mode: mode, cells: cellsPayload(values, cells) })
    } catch {
      // `Flash` dit pourquoi ; la saisie reste là.
    } finally {
      setBusy(false)
    }
  }

  const ready = items.length > 0 && accounts.length > 0
  return (
    <>
      <Head title={title} />
      <UnsavedGuard dirty={dirty && !busy} />
      <PageHeader
        crumbs={[{ label: 'Fiches papier', href: urls.index }, { label: title }]}
        title={title}
        phrase={ready ? <GrandTotal cents={grand} /> : undefined}
        intro={notes ?? undefined}
        actions={
          <Button icon="pencil" href={urls.edit}>
            Modifier la fiche
          </Button>
        }
      />
      <div className="ui-stack">
        {photo && (
          <Disclosure summary="Photo de la fiche">
            <SheetPhoto photo={photo} large />
          </Disclosure>
        )}
        {!ready ? (
          <Empty
            title="Cette fiche ne peut pas encore s’encoder"
            action={
              items.length === 0 ? (
                <Button href={urls.catalog}>Ouvrir le catalogue</Button>
              ) : undefined
            }
          >
            {items.length === 0 ? `Le catalogue n’a aucun article actif pour le canal « ${channel} ».` : 'Aucun compte n’est actif.'}
          </Empty>
        ) : (
          <form className="ui-stack" onSubmit={submit} noValidate>
            <ChoiceField
              label="Je saisis"
              options={MODES}
              value={mode}
              hint="Changer de mode ne convertit pas ce qui est déjà tapé."
              onChange={(value) => {
                setMode(value)
                setDirty(true)
              }}
            />
            {locked.size > 0 && (
              <Notice tone="info" title="Des cases sont verrouillées">
                Leurs lignes sont sur un décompte déjà émis. Une correction passe par une contre-écriture sur le compte.
              </Notice>
            )}
            <div className="ui-card ui-enc-card">
              <table className="ui-enc">
                <caption className="ui-sr">{title} : un article par ligne, un compte par colonne</caption>
                <thead>
                  <tr>
                    <th scope="col">Article</th>
                    {accounts.map((account) => (
                      <th key={account.id} scope="col">
                        {account.name}
                        <small>{account.code}</small>
                      </th>
                    ))}
                  </tr>
                </thead>
                <tbody>
                  {items.map((item) => (
                    <tr key={item.id}>
                      <th scope="row">
                        {item.name}
                        {item.priceCents === null ? (
                          <small className="is-missing">Pas de prix à cette date</small>
                        ) : (
                          <small>
                            <Money cents={item.priceCents} /> / {item.unit}
                          </small>
                        )}
                      </th>
                      {accounts.map((account) => {
                        const key = cellKey(account.id, item.id)
                        return (
                          <td key={account.id}>
                            <Cell
                              cellId={key}
                              label={`${item.name}, ${account.name}`}
                              value={values[key] ?? ''}
                              locked={locked.has(key)}
                              onChange={change}
                            />
                          </td>
                        )
                      })}
                    </tr>
                  ))}
                </tbody>
                <tfoot>
                  <tr>
                    <th scope="row">Total</th>
                    {accounts.map((account) => (
                      <td key={account.id}>
                        <Money cents={totals[account.id] ?? 0} strong />
                      </td>
                    ))}
                  </tr>
                </tfoot>
              </table>
            </div>
            <div className="ui-enc-foot">
              <Button type="submit" variant="primary" loading={busy} disabled={unreadable > 0}>
                Enregistrer la fiche
              </Button>
              <p className="ui-hint" role="status">
                {unreadable > 0
                  ? `${unreadable} case${unreadable > 1 ? 's' : ''} en rouge ne se li${unreadable > 1 ? 'sen' : ''}t pas comme un nombre.`
                  : 'Une case vide n’écrit rien. Réenregistrer met les lignes à jour, sans doublon.'}
              </p>
            </div>
          </form>
        )}
      </div>
    </>
  )
}

function GrandTotal({ cents }: { cents: number }) {
  return (
    <>
      <Money cents={cents} strong /> sur la fiche.
    </>
  )
}

// Des centaines de cases : seule celle qu'on tape se redessine.
const Cell = memo(function Cell({
  cellId,
  label,
  value,
  locked,
  onChange,
}: {
  cellId: string
  label: string
  value: string
  locked: boolean
  onChange: (key: string, value: string) => void
}) {
  return (
    <input
      type="text"
      inputMode="decimal"
      autoComplete="off"
      aria-label={label}
      aria-invalid={isUnreadableCell(value) || undefined}
      data-column={cellId.split(':')[0]}
      value={value}
      disabled={locked}
      onChange={(event) => onChange(cellId, event.target.value)}
      onKeyDown={followColumn}
    />
  )
})

// En bout de colonne, Tab reprend son cours normal ; Entrée n'envoie jamais la
// fiche depuis une case.
function followColumn(event: KeyboardEvent<HTMLInputElement>) {
  if (event.key !== 'Tab' && event.key !== 'Enter') return
  const cell = event.currentTarget
  const column = Array.from(cell.closest('table')?.querySelectorAll<HTMLInputElement>(`input[data-column="${cell.dataset.column}"]:enabled`) ?? [])
  const next = column[column.indexOf(cell) + (event.shiftKey ? -1 : 1)]
  if (next || event.key === 'Enter') event.preventDefault()
  next?.focus()
  next?.select()
}
