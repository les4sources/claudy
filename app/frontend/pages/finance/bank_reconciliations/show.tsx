// Comptabilité › Banque › Rapprochement bancaire (Michael, 2026-12-22) : par
// structure et à une date, la banque contre le grand livre, et de quoi l'écart
// est fait. Rendu par `Finance::BankReconciliationsController#show`.
import { Head, router } from '@inertiajs/react'
import { useState } from 'react'

import { Amount, parts, type Detail, type DetailSource } from '../../../components/finance/Amount'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Button, Card, DateField, Disclosure, Empty, Money, Notice, PageHeader, Segmented, Status, Table, type Column, type Segment } from '../../../components/ui'
import { formatCents } from '../../../utils/money'

export type Other = { id: number; dateLabel: string; reference: string; label: string; cents: number; url: string }

type Share = { label: string; cents: number; detail?: DetailSource; dateLabel?: string; url?: string }

export type Row = {
  accountId: number
  code: string
  name: string
  cashAccounts: string[]
  kind: 'bank' | 'cash'
  anchor: { dateLabel: string; source: string; covered: boolean } | null
  bankCents: number | null
  ledgerCents: number
  differenceCents: number | null
  reconciled: boolean
  unpostedCents: number
  unpostedCount: number
  unpostedUrl: string
  bankStartCents: number | null
  bankStartLabel: string
  openingCents: number
  openingGapCents: number | null
  others: Other[]
  othersCents: number
  mismatchCents: number
  unexplainedCents: number | null
  earlierUnpostedCount: number
  ledgerUrl: string
  details: { bank: Share[]; ledger: string; yearLines: string; unposted: string; opening: string; mismatches: Share[] }
}

export type Props = {
  guide: GuideProps
  entities: Segment[]
  legalEntityId: number | null
  date: string
  dateLabel: string
  quickDates: Segment[]
  fiscalYear: string | null
  startLabel: string | null
  rows: Row[]
  url: string
}

type Step = { key: string; label: React.ReactNode; cents: number | null; detail?: DetailSource; strong?: boolean; tone?: 'muted' }

const plural = (count: number, one: string, many: string) => (count === 1 ? `1 ${one}` : `${count} ${many}`)

function RowStatus({ row }: { row: Row }) {
  if (row.bankCents === null) return <Status kind="off" label={row.kind === 'cash' ? 'Pas de comptage' : 'Pas de relevé'} />
  if (row.reconciled) return <Status kind="ok" label="Rapproché" />
  return <Status kind="todo" label={`Écart de ${formatCents(Math.abs(row.differenceCents ?? 0))}`} />
}

function Reconciliation({ row, dateLabel, startLabel }: { row: Row; dateLabel: string; startLabel: string | null }) {
  const source = row.kind === 'cash' ? 'le comptage' : 'la banque'
  const { bank, ledger, yearLines, unposted, opening, mismatches } = row.details
  const over = `${row.code} ${row.name}`
  const shares = (title: string, rows: Share[]): Detail => ({ title, over, rows: rows.map((share, index) => ({ key: String(index), ...share })) })
  const bankDetail = shares(`Solde selon ${source}`, bank)
  const bankStart = parts(`Solde au ${row.bankStartLabel}`, [[`Solde au ${dateLabel}`, row.bankCents ?? 0, bankDetail], ['Lignes de l’exercice', (row.bankCents ?? 0) - (row.bankStartCents ?? 0), yearLines, 'minus']], over)
  const steps: Step[] = [
    {
      key: 'bank',
      label: (
        <>
          Solde selon {source} au {dateLabel}
          {row.anchor && <div className="ui-small ui-muted">{`D’après ${row.anchor.source} du ${row.anchor.dateLabel}${row.anchor.covered ? '' : ', puis les lignes de Claudy'}`}</div>}
        </>
      ),
      cents: row.bankCents,
      detail: bankDetail,
    },
    {
      key: 'ledger',
      label: (
        <>
          Solde du grand livre au {dateLabel}{' '}
          <a className="ui-small" href={row.ledgerUrl}>
            Ouvrir le grand livre
          </a>
        </>
      ),
      cents: row.ledgerCents,
      detail: ledger,
    },
    { key: 'difference', label: 'Écart', cents: row.differenceCents, detail: parts('Écart', [[`Solde selon ${source}`, row.bankCents ?? 0, bankDetail], ['Solde du grand livre', row.ledgerCents, ledger, 'minus']], over), strong: true },
  ]
  if (row.bankCents !== null && !row.reconciled) {
    steps.push(
      {
        key: 'unposted',
        label: (
          <>
            {`Lignes ${row.kind === 'cash' ? 'de caisse' : 'de banque'} pas encore au grand livre (${plural(row.unpostedCount, 'ligne', 'lignes')}${startLabel ? ` depuis le ${startLabel}` : ''})`}{' '}
            {row.unpostedCount > 0 && (
              <a className="ui-small" href={row.unpostedUrl}>
                Voir les lignes
              </a>
            )}
          </>
        ),
        cents: row.unpostedCents,
        detail: unposted,
        tone: 'muted',
      },
      {
        key: 'opening',
        label: (
          <>
            Écart d’ouverture
            <div className="ui-small ui-muted">
              {source === 'la banque' ? 'Banque' : 'Caisse'} au {row.bankStartLabel} : <Amount cents={row.bankStartCents ?? 0} detail={bankStart} /> · à-nouveau du compte :{' '}
              <Amount cents={row.openingCents} detail={opening} />
            </div>
          </>
        ),
        cents: row.openingGapCents,
        detail: parts('Écart d’ouverture', [[`Solde au ${row.bankStartLabel}`, row.bankStartCents ?? 0, bankStart], ['À-nouveau du compte', row.openingCents, opening, 'minus']], over),
        tone: 'muted',
      },
      {
        key: 'others',
        label: `Écritures du compte sans ligne ${row.kind === 'cash' ? 'de caisse' : 'de banque'} (${plural(row.others.length, 'écriture', 'écritures')})`,
        cents: -row.othersCents,
        detail: { title: 'Écritures sans ligne de banque', over, rows: row.others.map((o) => ({ key: String(o.id), label: o.label, sub: o.reference, dateLabel: o.dateLabel, cents: -o.cents, entryId: o.id })) },
        tone: 'muted',
      },
    )
    if (row.mismatchCents !== 0) steps.push({ key: 'mismatch', label: 'Lignes passées pour un autre montant', cents: row.mismatchCents, detail: shares('Lignes passées pour un autre montant', mismatches), tone: 'muted' })
    if (row.unexplainedCents) {
      steps.push({ key: 'rest', label: 'Reste : des lignes passées dans un autre exercice que leur date', cents: row.unexplainedCents, strong: true })
    }
  }

  const columns: Column<Step>[] = [
    { key: 'label', label: 'Rapprochement', render: (step) => (step.strong ? <strong>{step.label}</strong> : step.label), mobile: 'title' },
    {
      key: 'amount',
      label: 'Montant',
      align: 'right',
      mobile: 'aside',
      render: (step) => (step.cents === null ? '—' : <Amount cents={step.cents} detail={step.detail} strong={step.strong} />),
    },
  ]
  return <Table columns={columns} rows={steps} rowKey={(step) => step.key} rowClass={(step) => (step.tone === 'muted' ? 'ui-rec-part' : undefined)} />
}

function Others({ others }: { others: Other[] }) {
  const columns: Column<Other>[] = [
    { key: 'date', label: 'Date', render: (o) => o.dateLabel, mobile: 'line' },
    {
      key: 'label',
      label: 'Écriture',
      mobile: 'title',
      render: (o) => (
        <>
          <a href={o.url}>{o.label}</a>
          <div className="ui-small ui-muted">{o.reference}</div>
        </>
      ),
    },
    { key: 'amount', label: 'Montant', align: 'right', mobile: 'aside', render: (o) => <Money cents={o.cents} signed /> },
  ]
  return (
    <Disclosure summary="Les écritures sans ligne de banque" count={others.length}>
      <Table columns={columns} rows={others} rowKey={(o) => o.id} />
    </Disclosure>
  )
}

export default function Show({ guide, entities, legalEntityId, date, dateLabel, quickDates, fiscalYear, startLabel, rows, url }: Props) {
  const [chosen, setChosen] = useState(date)
  const show = (day: string) => router.get(url, { legal_entity_id: legalEntityId ?? undefined, date: day })

  return (
    <>
      <Head title="Rapprochement bancaire" />
      <PageHeader
        dense
        title="Rapprochement bancaire"
        phrase={`Au ${dateLabel}${fiscalYear ? ` · exercice ${fiscalYear}` : ''} : le solde de chaque relevé contre le grand livre.`}
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <div className="ui-form-row" style={{ alignItems: 'end' }}>
          <Segmented label="Structure" items={entities} />
          <form
            className="ui-inline-form"
            style={{ display: 'flex', gap: 8, alignItems: 'end', flexWrap: 'wrap' }}
            onSubmit={(event) => {
              event.preventDefault()
              show(chosen)
            }}
          >
            <DateField label="Date" value={chosen} onChange={(event) => setChosen(event.target.value)} />
            <Button type="submit">Afficher</Button>
          </form>
        </div>
        {quickDates.length > 0 && <Segmented label="Dates" items={quickDates} />}
        {!fiscalYear && <Notice tone="todo">Aucun exercice ne couvre cette date pour cette structure : le grand livre est lu sur tout l’historique.</Notice>}
        {rows.length === 0 && <Empty title="Aucun compte de banque ni de caisse">Cette structure n’a pas encore de compte de trésorerie.</Empty>}
        {rows.map((row) => (
          <Card key={row.accountId} title={`${row.code} ${row.name}`} sub={row.cashAccounts.join(' · ')} badge={<RowStatus row={row} />}>
            <div className="ui-stack">
              {row.bankCents === null && (
                <Notice tone="todo">
                  {row.kind === 'cash'
                    ? 'Aucun comptage validé : compte la caisse (Banque › Caisse) pour la rapprocher.'
                    : 'Aucun relevé importé pour ce compte : dépose son CODA ou son export (Banque › Relevés CODA).'}
                </Notice>
              )}
              {row.anchor && !row.anchor.covered && (
                <Notice tone="todo">
                  {`Le dernier ${row.kind === 'cash' ? 'comptage' : 'relevé'} date du ${row.anchor.dateLabel}. ${
                    row.kind === 'cash' ? 'Compte la caisse' : 'Dépose le relevé'
                  } jusqu’au ${dateLabel} pour que le solde ne repose que sur ${row.kind === 'cash' ? 'le comptage' : 'la banque'}.`}
                </Notice>
              )}
              {row.earlierUnpostedCount > 0 && (
                <Notice tone="todo">{`${plural(row.earlierUnpostedCount, 'ligne d’avant l’exercice n’est', 'lignes d’avant l’exercice ne sont')} jamais passée${row.earlierUnpostedCount === 1 ? '' : 's'} au grand livre : elles faussent l’écart d’ouverture.`}</Notice>
              )}
              <Reconciliation row={row} dateLabel={dateLabel} startLabel={startLabel} />
              {row.others.length > 0 && <Others others={row.others} />}
            </div>
          </Card>
        ))}
      </div>
    </>
  )
}
