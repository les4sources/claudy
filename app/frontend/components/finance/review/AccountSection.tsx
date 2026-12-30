import { router } from '@inertiajs/react'
import { useEffect, useId, useRef, useState } from 'react'

import { keep } from '../../../utils/visits'
import { explain, fetchJson } from '../../stays/sheet'
import { Badge, Button, Money, Notice, Skeleton, Status, Table, type Column, type SelectOption } from '../../ui'
import { Amount } from '../Amount'
import { OpenHere } from '../EntryDetails'
import { withMoved, type Refusal } from '../ledger/types'
import { ChangeAccount } from './AccountPicker'
import type { AccountLines, ReviewAccount, ReviewLine } from './types'

type Row = ReturnType<typeof withMoved<ReviewLine>>[number]

// Un compte de la revue. Ouvert, il demande ses lignes quand il arrive à
// l'écran : l'année entière peut rester ouverte sans tout charger d'un coup.
export function AccountSection({
  account,
  open,
  searching,
  targets,
  refusal,
  onToggle,
  onApproved,
  onReadEntry,
}: {
  account: ReviewAccount
  open: boolean
  // Une recherche ne montre qu'une partie du compte : on ne le juge pas dessus.
  searching: boolean
  targets: SelectOption[]
  refusal?: Refusal | null
  onToggle: () => void
  onApproved: () => void
  onReadEntry: (line: ReviewLine) => void
}) {
  const bodyId = useId()
  const box = useRef<HTMLElement>(null)
  const seen = useSeen(box, open)
  const { data, error, forget } = useLines(account, open && seen)
  const [moved, setMoved] = useState<{ line: ReviewLine; account: { id: string; label: string } }[]>([])
  const [editing, setEditing] = useState<number | null>(null)
  const [sending, setSending] = useState(false)
  const fresh = new Set(account.freshIds)

  const approve = () =>
    router.post(account.url, { line_ids: data?.lines.map((line) => line.id) ?? [] }, { ...keep, only: ['review'], onStart: () => setSending(true), onFinish: () => setSending(false), onSuccess: onApproved })
  const reopen = () => router.delete(account.url, { ...keep, only: ['review'] })

  const stopEditing = (line: ReviewLine) => {
    setEditing(null)
    // Le clavier repart de la ligne qu'on vient de corriger.
    requestAnimationFrame(() => document.getElementById(`compte-${line.id}`)?.focus())
  }

  const columns: Column<Row>[] = [
    { key: 'date', label: 'Date', render: ({ line }) => <span className="ui-nowrap">{line.dateLabel}</span> },
    {
      key: 'entry',
      label: 'Écriture',
      render: ({ line }) => (
        <OpenHere href={line.url} onOpen={() => onReadEntry(line)}>
          {line.reference}
        </OpenHere>
      ),
    },
    {
      key: 'label',
      label: 'Libellé',
      mobile: 'title',
      render: ({ line }) => (
        <>
          {line.label} {fresh.has(line.id) && <Badge tone="yellow">Nouvelle</Badge>}
          {line.note && <span className="ui-bk-under">{line.note}</span>}
        </>
      ),
    },
    { key: 'party', label: 'Tiers', render: ({ line }) => line.thirdParty },
    { key: 'team', label: 'Pôle', render: ({ line }) => line.team },
    {
      key: 'account',
      label: 'Compte',
      render: ({ line, moved: to }) => {
        const code = (to?.label ?? account.code).split(' ')[0]
        if (!line.changeUrl) return code
        return (
          <button
            type="button"
            id={`compte-${line.id}`}
            className={`ui-bk-acc${to ? ' is-moved' : ''}`}
            title={to ? `Passée au ${to.label}` : 'Changer le compte'}
            aria-expanded={editing === line.id}
            aria-label={`${to ? `Passée au ${to.label}, changer encore` : `Changer le compte ${code}`} : ${line.label}, ${line.dateLabel}`}
            onClick={() => setEditing(editing === line.id ? null : line.id)}
          >
            {to && <span aria-hidden="true">→ </span>}
            {code}
          </button>
        )
      },
    },
    { key: 'debit', label: 'Débit', align: 'right', render: ({ line }) => (line.debitCents > 0 ? <Money cents={line.debitCents} /> : null) },
    { key: 'credit', label: 'Crédit', align: 'right', render: ({ line }) => (line.creditCents > 0 ? <Money cents={line.creditCents} /> : null) },
  ]

  return (
    <section ref={box} id={`revue-${account.id}`} className={`ui-card ui-bk-rev${account.done ? ' is-done' : ''}`} aria-label={account.label}>
      <header className="ui-bk-rev-h">
        <h2>
          <button type="button" className="ui-bk-rev-t" aria-expanded={open} aria-controls={bodyId} onClick={onToggle}>
            <svg className={`ui-disc-chev${open ? ' is-open' : ''}`} viewBox="0 0 12 12" width="12" height="12" aria-hidden="true">
              <path d="M4 2.5 7.5 6 4 9.5" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" />
            </svg>
            {account.label}
          </button>
        </h2>
        <span className="ui-bk-rev-n">{lines(account.count)}</span>
        {account.done ? (
          <Status kind="ok" label="Relu" />
        ) : (
          account.freshIds.length > 0 && <Status kind="todo" label={account.freshIds.length === 1 ? '1 nouvelle ligne' : `${account.freshIds.length} nouvelles lignes`} />
        )}
        <span className="ui-bk-rev-s">
          <Amount cents={account.closingCents} detail={account.detail} label={`Solde du ${account.code}`} strong />
        </span>
      </header>
      {open && (
        <div id={bodyId} className="ui-bk-rev-b">
          {error ? (
            <Notice tone="no">{error}</Notice>
          ) : !data ? (
            // À peu près la hauteur des lignes à venir : la page ne saute pas.
            <div style={{ minHeight: Math.min(account.count, 40) * 44 }}>
              <Skeleton lines={Math.min(account.count, 8)} />
            </div>
          ) : (
            <>
              <Table
                caption={`Les lignes du ${account.label}`}
                columns={columns}
                rows={withMoved(data.lines, moved)}
                rowKey={({ line }) => line.id}
                rowClass={(row) => (row.moved ? 'is-muted' : undefined)}
                detail={({ line, moved: to }) =>
                  editing === line.id && line.changeUrl ? (
                    <ChangeAccount
                      line={{ id: line.id, changeUrl: line.changeUrl }}
                      current={to?.id ?? String(account.id)}
                      targets={targets}
                      refusal={refusal}
                      onDone={(target) => {
                        setMoved((before) => [...before.filter((one) => one.line.id !== line.id), { line, account: target }])
                        forget(line.id)
                        stopEditing(line)
                      }}
                      onClose={() => stopEditing(line)}
                    />
                  ) : null
                }
              />
              <footer className="ui-bk-rev-f">
                <p className="ui-hint">
                  {data.cancelled && (
                    <>
                      {lines(data.cancelled.count)} de contre-passation, qui s’annulent, ne sont pas montrées. <a href={data.cancelled.url}>Voir le grand livre</a>
                    </>
                  )}
                  {account.reviewed && !data.cancelled && `Relu le ${account.reviewed}`}
                </p>
                {!searching &&
                  account.count > 0 &&
                  (account.done ? (
                    <Button small variant="ghost" onClick={reopen}>
                      À relire
                    </Button>
                  ) : (
                    <Button small variant="primary" icon="check" loading={sending} onClick={approve}>
                      Tout est bon
                    </Button>
                  ))}
              </footer>
            </>
          )}
        </div>
      )}
    </section>
  )
}

const lines = (count: number) => `${count} ligne${count > 1 ? 's' : ''}`

// Vrai dès que le bloc est passé près de l'écran.
function useSeen(box: React.RefObject<HTMLElement | null>, watch: boolean) {
  const [seen, setSeen] = useState(false)
  useEffect(() => {
    if (!watch || seen || !box.current) return
    if (typeof IntersectionObserver === 'undefined') return setSeen(true)
    const observer = new IntersectionObserver((entries) => entries.some((entry) => entry.isIntersecting) && setSeen(true), { rootMargin: '600px 0px' })
    observer.observe(box.current)
    return () => observer.disconnect()
  }, [box, watch, seen])
  return seen
}

// Les lignes du compte, relues quand son empreinte change. Les anciennes
// restent à l'écran pendant ce temps.
function useLines(account: ReviewAccount, wanted: boolean) {
  const [data, setData] = useState<AccountLines>()
  const [error, setError] = useState<string>()
  const { url, stamp } = account
  useEffect(() => {
    if (!wanted) return
    let current = true
    fetchJson<AccountLines>(url)
      .then(({ status, body }) => {
        if (!current) return
        if (status === 200) setData(body)
        setError(status === 200 ? undefined : 'Ces lignes n’ont pas pu se charger. Recharge la page.')
      })
      .catch((failure) => current && setError(explain(failure)))
    return () => {
      current = false
    }
  }, [url, stamp, wanted])
  const forget = (id: number) => setData((before) => before && { ...before, lines: before.lines.filter((line) => line.id !== id) })
  return { data, error, forget }
}
