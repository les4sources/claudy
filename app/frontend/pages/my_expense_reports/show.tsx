// Une de mes notes de frais (Michael 2026-12-09) : ce que le membre a remis, où
// ça en est, les numéros à écrire sur ses tickets papier, et le fil où la compta
// lui pose ses questions. Les gestes de la compta restent sur sa fiche à elle
// (`finance/expense_reports#show`).
import { Head, Link } from '@inertiajs/react'

import { CommentThread, type ThreadProps } from '../../components/comments/CommentThread'
import type { ReportSummary } from '../../components/expense_reports/types'
import { ActionButton, Card, Code, Facts, Icon, Money, Notice, PageHeader, Status, Table, type Column } from '../../components/ui'

type Line = {
  id: number
  date: string
  label: string
  supplier: string | null
  team: string | null
  amountCents: number
  receipt: { label: string; url?: string; number?: string | null; missing?: boolean } | null
}

export type Props = {
  report: ReportSummary & {
    mileage: boolean
    beneficiary: string | null
    iban: string | null
    entity: string | null
    submittedOn: string | null
    processedOn: string | null
    paidOn: string | null
    notes: string | null
    lines: Line[]
    paperTickets: { number: string; label: string; amountCents: number }[]
  }
  thread: ThreadProps
  indexUrl: string
}

export default function Show({ report, thread, indexUrl }: Props) {
  const columns: Column<Line>[] = [
    {
      key: 'label',
      label: report.mileage ? 'Trajet' : 'Dépense',
      render: (line) => (
        <>
          <b>{line.label}</b>
          {line.supplier && <span className="ui-row-s"> {line.supplier}</span>}
        </>
      ),
    },
    { key: 'date', label: 'Date', render: (line) => line.date },
    { key: 'team', label: 'Pôle', render: (line) => line.team ?? '—' },
    ...(report.mileage ? [] : [{ key: 'receipt', label: 'Pièce', render: (line: Line) => <Receipt receipt={line.receipt} /> }]),
    { key: 'amount', label: 'Montant', align: 'right', mobile: 'aside', render: (line) => <Money cents={line.amountCents} /> },
  ]
  return (
    <>
      <Head title={report.title} />
      <PageHeader
        crumbs={[{ label: 'Mes notes de frais', href: indexUrl }, { label: report.title }]}
        tags={<Status {...report.status} />}
        title={report.title}
        phrase={report.hint}
        actions={
          report.editUrl && (
            <>
              <Link className="ui-btn ui-btn-p" href={report.editUrl}>
                <Icon name="pencil" size={18} />
                Modifier
              </Link>
              <ActionButton
                href={report.url}
                method="delete"
                icon="trash"
                variant="ghost"
                confirm={{ title: 'Supprimer cette note ?', text: 'La compta ne la verra plus.', confirmLabel: 'Supprimer la note', danger: true }}
              >
                Supprimer
              </ActionButton>
            </>
          )
        }
      />
      <div className="ui-stack">
        {report.paperTickets.length > 0 && (
          <Notice tone="todo" title="Tes tickets papier : numérote-les et dépose-les">
            <p>
              Écris sur chaque ticket le numéro de sa ligne. Dépose ensuite tous les tickets dans le bac <strong>« Admin »</strong>, attachés ensemble, dans la
              farde plastique à ton nom.
            </p>
            <ul>
              {report.paperTickets.map((ticket) => (
                <li key={ticket.number}>
                  <Code>{ticket.number}</Code> {ticket.label} · <Money cents={ticket.amountCents} />
                </li>
              ))}
            </ul>
          </Notice>
        )}
        <Card title={report.mileage ? 'Les trajets' : 'Les dépenses'}>
          <Table columns={columns} rows={report.lines} rowKey={(line) => line.id} totals={{ label: 'Total', values: { amount: <Money cents={report.totalCents} strong /> } }} />
        </Card>
        <Card title="La note">
          <Facts
            missing="Pas encore"
            items={[
              { label: 'Bénéficiaire', value: report.beneficiary },
              {
                label: 'Remboursée sur',
                value: report.iban ? <Code>{report.iban}</Code> : 'Pas d’IBAN sur ta fiche : la compta ne saura pas où virer. Demande-lui de l’ajouter.',
              },
              { label: 'Structure', value: report.entity },
              { label: 'Remise le', value: report.submittedOn },
              { label: 'Traitée le', value: report.processedOn },
              { label: 'Payée le', value: report.paidOn },
              ...(report.notes ? [{ label: 'Notes', value: <span className="whitespace-pre-line">{report.notes}</span> }] : []),
            ]}
          />
        </Card>
        <CommentThread thread={thread} title="Échanges avec la compta" />
      </div>
    </>
  )
}

function Receipt({ receipt }: { receipt: Line['receipt'] }) {
  if (!receipt) return <>—</>
  if (receipt.url) {
    return (
      <a className="ui-card-link" href={receipt.url} target="_blank" rel="noopener">
        {receipt.label}
      </a>
    )
  }
  if (receipt.missing) return <Status kind="todo" label={receipt.label} />
  return (
    <>
      {receipt.label} {receipt.number && <Code>{receipt.number}</Code>}
    </>
  )
}
