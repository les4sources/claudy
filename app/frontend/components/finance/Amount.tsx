// UN MONTANT QUI S'OUVRE (demande de Gaëlle, 2026-12-29) : partout où la
// Comptabilité montre une somme, un clic donne ce qui la compose, et on descend
// jusqu'à l'écriture. Le détail vient d'une adresse que Rails donne
// (`Bookkeeping::Details`) ou, quand ses parts sont déjà à l'écran, de la page
// elle-même (`parts`). Sans `detail`, c'est un montant ordinaire.
import { useEffect, useState, type ReactNode } from 'react'
import { createPortal } from 'react-dom'

import { formatCents } from '../../utils/money'
import { explain, fetchJson } from '../stays/sheet'
import { Button, Dialog, Empty, Money, Notice, Skeleton, Table, type Column } from '../ui'
import { EntryDetails, type Entry } from './EntryDetails'

export type DetailRow = {
  key: string
  label: string
  cents: number
  dateLabel?: string | null
  sub?: string | null
  // Où aller plus loin : l'écriture, un détail plus fin, ou une fiche.
  entryId?: number | null
  detail?: DetailSource | null
  url?: string | null
  // Un montant retranché : sa ligne est négative, son propre détail ne l'est pas.
  minus?: boolean
}

export type Detail = {
  title: string
  over?: string | null
  note?: string | null
  rows: DetailRow[]
  link?: { label: string; url: string } | null
}

export type DetailSource = string | Detail

// `{ href }` : la part mène à une page plutôt qu'à un détail.
export type Part = [label: string, cents: number, detail?: DetailSource | { href: string } | null, minus?: 'minus']

const isLink = (detail: Part[2]): detail is { href: string } => typeof detail === 'object' && detail !== null && 'href' in detail

// Un détail bâti par la page, avec ce qu'elle montre déjà. Une part à zéro se tait.
export const parts = (title: string, rows: Part[], over?: string | null): Detail => ({
  title,
  over,
  rows: rows
    .filter(([, cents]) => cents !== 0)
    .map(([label, cents, detail, minus], index) => ({
      key: String(index),
      label: minus ? `${label}, à retrancher` : label,
      cents: minus ? -cents : cents,
      minus: Boolean(minus),
      ...(isLink(detail) ? { url: detail.href } : { detail }),
    })),
})

// La même adresse pour une autre colonne d'un tableau (« debit », « solde »).
export const column = (url: string, name: 'report' | 'debit' | 'credit' | 'mouvement' | 'solde') => `${url}&colonne=${name}`

export const sumOf = <T,>(rows: T[], pick: (row: T) => number) => rows.reduce((total, row) => total + pick(row), 0)

export function Amount({
  cents,
  detail,
  label = 'Voir le détail',
  ...look
}: {
  cents: number
  detail?: DetailSource | null
  // Ce que le bouton dit à un lecteur d'écran, avant le montant.
  label?: string
  signed?: boolean
  strong?: boolean
  whole?: boolean
}) {
  const [open, setOpen] = useState(false)
  const money = <Money cents={cents} {...look} />
  if (!detail || cents === 0) return money

  return (
    <>
      <button type="button" className="ui-amt" title={label} onClick={() => setOpen(true)}>
        <span className="ui-sr">{label} : </span>
        {money}
      </button>
      {open && <AmountDialog cents={cents} detail={detail} onClose={() => setOpen(false)} />}
    </>
  )
}

type Step = { kind: 'detail'; source: DetailSource; cents: number } | { kind: 'entry'; id: number }

// Posée au bout de la page : une fenêtre ne vit pas dans une cellule, un
// bandeau ou un formulaire. Les clics ne remontent pas jusqu'à la ligne.
export function AmountDialog({ cents, detail, onClose }: { cents: number; detail: DetailSource; onClose: () => void }) {
  const [steps, setSteps] = useState<Step[]>([{ kind: 'detail', source: detail, cents }])
  const step = steps[steps.length - 1]
  const enter = (next: Step) => setSteps((before) => [...before, next])
  const back = steps.length > 1 && (
    <Button small icon="left" onClick={() => setSteps((before) => before.slice(0, -1))}>
      Retour
    </Button>
  )
  return createPortal(
    <div style={{ display: 'contents' }} onClick={(event) => event.stopPropagation()} onSubmit={(event) => event.stopPropagation()}>
      {step.kind === 'entry' ? (
        <EntryStep key={`e${step.id}`} id={step.id} back={back} onOpen={(id) => enter({ kind: 'entry', id })} onClose={onClose} />
      ) : (
        <DetailStep key={steps.length} step={step} back={back} onEnter={enter} onClose={onClose} />
      )}
    </div>,
    document.body,
  )
}

// Ce qu'une adresse répond, gardé le temps de la fenêtre.
function useJson<T>(url: string | null) {
  const [state, setState] = useState<{ body?: T; error?: string }>({})
  useEffect(() => {
    if (!url) return
    let current = true
    setState({})
    fetchJson<T>(url)
      .then(({ status, body }) => current && setState(status === 200 ? { body } : { error: 'Ce détail n’existe plus. Recharge la page.' }))
      .catch((error) => current && setState({ error: explain(error) }))
    return () => {
      current = false
    }
  }, [url])
  return state
}

function DetailStep({ step, back, onEnter, onClose }: { step: { source: DetailSource; cents: number }; back: ReactNode; onEnter: (step: Step) => void; onClose: () => void }) {
  const { source, cents } = step
  const { body, error } = useJson<{ detail: Detail }>(typeof source === 'string' ? source : null)
  const detail = typeof source === 'string' ? body?.detail : source
  const total = detail ? sumOf(detail.rows, (row) => row.cents) : cents

  return (
    <Dialog
      open
      wide
      dirty={false}
      title={detail?.title ?? 'Le détail'}
      over={detail?.over ?? undefined}
      onClose={onClose}
      footer={
        (back || detail?.link) && (
          <>
            {back}
            {detail?.link && (
              <Button small variant="ghost" href={detail.link.url}>
                {detail.link.label}
              </Button>
            )}
          </>
        )
      }
    >
      <div className="ui-stack">
        {error ? (
          <Notice tone="no">{error}</Notice>
        ) : !detail ? (
          <Skeleton lines={6} />
        ) : (
          <>
            {detail.note && <Notice>{detail.note}</Notice>}
            {total !== cents && (
              <Notice tone="todo" title={`${formatCents(cents - total)} d’écart avec le montant affiché`}>
                L’écran montre {formatCents(cents)}, ce détail fait {formatCents(total)}. Le montant a été figé à sa date, ou des écritures ont changé depuis.
              </Notice>
            )}
            <Table
              caption={detail.title}
              columns={columnsFor(detail.rows, onEnter)}
              rows={detail.rows}
              rowKey={(row) => row.key}
              empty={<Empty title="Rien derrière ce montant">Aucune ligne ne le compose.</Empty>}
              totals={{ label: 'Total', values: { cents: <Money cents={total} strong /> } }}
            />
          </>
        )}
      </div>
    </Dialog>
  )
}

function columnsFor(rows: DetailRow[], onEnter: (step: Step) => void): Column<DetailRow>[] {
  const label: Column<DetailRow> = {
    key: 'label',
    label: 'Ce qui le compose',
    mobile: 'title',
    render: (row) => (
      <>
        <RowLabel row={row} onEnter={onEnter} />
        {row.sub && <span className="ui-bk-under">{row.sub}</span>}
      </>
    ),
  }
  const amount: Column<DetailRow> = { key: 'cents', label: 'Montant', align: 'right', mobile: 'aside', render: (row) => <Money cents={row.cents} /> }
  if (!rows.some((row) => row.dateLabel)) return [label, amount]
  // Le total du pied se pose sous la première colonne : la date vient après.
  return [label, { key: 'date', label: 'Date', render: (row) => <span className="ui-nowrap">{row.dateLabel}</span> }, amount]
}

function RowLabel({ row, onEnter }: { row: DetailRow; onEnter: (step: Step) => void }) {
  const next: Step | null = row.detail ? { kind: 'detail', source: row.detail, cents: row.minus ? -row.cents : row.cents } : row.entryId ? { kind: 'entry', id: row.entryId } : null
  if (next) {
    return (
      <button type="button" className="ui-amt-open" onClick={() => onEnter(next)}>
        {row.label}
      </button>
    )
  }
  return row.url ? <a href={row.url}>{row.label}</a> : <>{row.label}</>
}

function EntryStep({ id, back, onOpen, onClose }: { id: number; back: ReactNode; onOpen: (id: number) => void; onClose: () => void }) {
  const { body, error } = useJson<{ entry: Entry }>(`/finance/detail/ecriture/${id}`)
  const entry = body?.entry
  return (
    <Dialog
      open
      wide
      dirty={false}
      title={entry?.reference ?? 'L’écriture'}
      over={entry && `${entry.label} · ${entry.dateLabel}`}
      onClose={onClose}
      footer={
        <>
          {back}
          {entry && (
            <Button small variant="ghost" href={entry.url}>
              Ouvrir la page
            </Button>
          )}
        </>
      }
    >
      <div className="ui-stack">{error ? <Notice tone="no">{error}</Notice> : entry ? <EntryDetails entry={entry} onOpen={onOpen} /> : <Skeleton lines={6} />}</div>
    </Dialog>
  )
}
