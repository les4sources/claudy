import { useState } from 'react'

import { Code, Empty, Money, Stat, Stats, Table, type Column, type SelectOption } from '../../ui'
import { Amount, column } from '../Amount'
import { OpenHere, type Entry } from '../EntryDetails'
import { AccountDialog } from './AccountDialog'
import { EntryDialog } from './EntryDialog'
import { withMoved, type LedgerAccount, type LedgerRow, type MovedLine, type Refusal } from './types'

type Asked = { row: LedgerRow; kind: 'account' } | { row: LedgerRow; kind: 'entry'; entryId: number }

// Les lignes d'un compte. Deux fenêtres s'ouvrent d'ici, sans quitter la
// lecture : l'écriture entière, et le compte de la ligne à changer. La ligne
// partie reste à sa place, grisée, avec son nouveau compte ; les soldes, eux,
// ne la comptent plus.
export function LedgerLines({
  account,
  period,
  targets,
  entry,
  refusal,
}: {
  account: LedgerAccount
  period: { fromLabel: string; toLabel: string }
  targets: SelectOption[]
  entry?: Entry | null
  refusal?: Refusal | null
}) {
  const [moved, setMoved] = useState<MovedLine[]>([])
  const [asked, setAsked] = useState<Asked | null>(null)
  const rows = withMoved(account.lines, moved)
  const accountOf = (row: LedgerRow) => row.moved ?? { id: String(account.id), label: account.label }
  const close = () => setAsked(null)

  if (rows.length === 0) {
    return (
      <Empty title="Aucun mouvement sur ce compte pour cette période">
        Report au {period.fromLabel} : <Amount cents={account.openingCents} detail={column(account.detail, 'report')} />
      </Empty>
    )
  }

  const columns: Column<LedgerRow>[] = [
    { key: 'date', label: 'Date', mobile: 'line', render: ({ line }) => <span className="ui-nowrap">{line.dateLabel}</span> },
    {
      key: 'entry',
      label: 'Écriture',
      render: (row) => (
        <OpenHere href={row.line.url} onOpen={() => setAsked({ row, kind: 'entry', entryId: row.line.entryId })}>
          {row.line.reference}
        </OpenHere>
      ),
    },
    { key: 'label', label: 'Libellé', mobile: 'title', render: ({ line }) => line.label },
    {
      key: 'account',
      label: 'Compte',
      render: (row) => {
        const code = row.moved ? codeOf(row.moved.label) : account.code
        if (!row.line.changeUrl) return <Code>{code}</Code>
        return (
          <button
            type="button"
            className={`ui-bk-acc${row.moved ? ' is-moved' : ''}`}
            title={row.moved ? `Passée au ${row.moved.label}` : 'Changer le compte'}
            aria-label={`${row.moved ? `Passée au ${row.moved.label}, changer encore` : `Changer le compte ${code}`} : ${row.line.label}, ${row.line.dateLabel}`}
            onClick={() => setAsked({ row, kind: 'account' })}
          >
            {row.moved && <span aria-hidden="true">→ </span>}
            {code}
          </button>
        )
      },
    },
    { key: 'party', label: 'Tiers', render: ({ line }) => line.thirdParty },
    { key: 'team', label: 'Pôle', render: ({ line }) => line.team },
    { key: 'debit', label: 'Débit', align: 'right', render: ({ line }) => amount(line.debitCents) },
    { key: 'credit', label: 'Crédit', align: 'right', render: ({ line }) => amount(line.creditCents) },
    { key: 'balance', label: 'Solde', align: 'right', mobile: 'aside', render: (row) => (row.moved ? '—' : <Money cents={row.line.balanceCents} strong />) },
  ]

  return (
    <>
      <Stats label="Soldes du compte">
        <Stat label={`Report au ${period.fromLabel}`} value={<Amount cents={account.openingCents} detail={column(account.detail, 'report')} />} />
        <Stat label={`Solde au ${period.toLabel}`} value={<Amount cents={account.closingCents} detail={column(account.detail, 'solde')} />} />
      </Stats>
      <section className="ui-card ui-list-card" aria-label="Les lignes du compte">
        <Table
          caption={`Grand livre du compte ${account.label}`}
          columns={columns}
          rows={rows}
          rowKey={(row) => row.line.id}
          rowClass={(row) => (row.moved ? 'is-muted' : undefined)}
        />
      </section>
      {asked?.kind === 'entry' && (
        <EntryDialog
          line={asked.row.line}
          entryId={asked.entryId}
          entry={entry}
          onOpen={(entryId) => setAsked({ row: asked.row, kind: 'entry', entryId })}
          onChange={asked.row.line.changeUrl ? () => setAsked({ row: asked.row, kind: 'account' }) : undefined}
          onClose={close}
        />
      )}
      {asked?.kind === 'account' && (
        <AccountDialog
          line={asked.row.line}
          current={accountOf(asked.row)}
          targets={targets}
          refusal={refusal}
          onDone={(target) => {
            const { line } = asked.row
            setMoved((before) => [...before.filter((one) => one.line.id !== line.id), { line, account: target }])
            close()
          }}
          onClose={close}
        />
      )}
    </>
  )
}

const amount = (cents: number) => (cents > 0 ? <Money cents={cents} /> : null)
const codeOf = (label: string) => label.split(' ')[0]
