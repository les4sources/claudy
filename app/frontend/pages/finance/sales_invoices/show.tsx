// LA FICHE D'UNE FACTURE DE VENTE : le PDF, ce qu'elle facture, et les lignes
// de banque qui l'ont réglée. Rendu par `Finance::SalesInvoicesController#show`.
import { Head, Link } from '@inertiajs/react'

import { DocumentViewer } from '../../../components/finance/DocumentViewer'
import { AttachChoice, type AttachChoiceProps } from '../../../components/sales_invoices/AttachChoice'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import {
  ActionButton,
  Card,
  Code,
  Empty,
  Facts,
  Icon,
  Money,
  PageHeader,
  Status,
  Table,
  type Column,
  type Fact,
  type StatusKind,
} from '../../../components/ui'
import { formatCents } from '../../../utils/money'

type Linked = { number: string; url: string; cents: number }
type Line = { id: number; account: string | null; label: string; team: string | null; netCents: number; vatCents: number; vatRate: number; totalCents: number }

export type Props = {
  guide: GuideProps
  invoice: {
    label: string
    status: { kind: StatusKind; label: string }
    creditNote: boolean
    totalCents: number
    remainingCents: number | null
    issuedOn: string
    entity: string
    thirdParty: string | null
    customer: { name: string; url: string } | null
    paymentReference: string | null
    notes: string | null
    creditedInvoice: Linked | null
    creditNotes: Linked[]
  }
  document: { name: string; viewer: 'pdf' | 'image'; url: string; downloadUrl: string } | null
  lines: Line[]
  posting: { mode: 'on_payment' | 'attached' | 'posted' | 'pending'; entry: { reference: string; url: string } | null }
  allocations: { id: number; label: string; team: string | null; cents: number; entry: { date: string; url: string } | null }[]
  sources: { id: number; label: string; url: string | null; dates: string | null; cents: number | null; detachUrl: string | null }[]
  attachSource: { options: AttachChoiceProps['options']; url: string; invoiceId: string } | null
  withdraw: { url: string; consequence: string | null } | null
  urls: { index: string; edit: string; unallocated: string; creditNote: string | null }
}

export default function Show({ guide, invoice, document, lines, posting, allocations, sources, attachSource, withdraw, urls }: Props) {
  return (
    <>
      <Head title={invoice.label} />
      <PageHeader
        dense
        crumbs={[{ label: 'Ventes', href: urls.index }, { label: invoice.label }]}
        title={invoice.label}
        tags={<Status {...invoice.status} />}
        phrase={formatCents(invoice.totalCents)}
        actions={
          <>
            {withdraw && (
              <ActionButton
                href={withdraw.url}
                method="delete"
                variant="ghost"
                icon="trash"
                confirm={{ title: `Retirer « ${invoice.label} » du registre ?`, text: withdraw.consequence, confirmLabel: 'Retirer du registre', danger: true }}
              >
                Retirer du registre
              </ActionButton>
            )}
            {urls.creditNote && (
              <Link className="ui-btn" href={urls.creditNote}>
                Émettre une note de crédit
              </Link>
            )}
            <Link className="ui-btn" href={urls.edit}>
              <Icon name="pencil" size={18} />
              Modifier
            </Link>
          </>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <div className="ui-bk-split">
          <div className="ui-stack">
            <Card title={invoice.creditNote ? 'La note de crédit' : 'La facture'}>
              <Facts items={facts(invoice)} />
            </Card>
            {lines.length > 0 && (
              <Card title="Les lignes">
                <Table caption="Les lignes de la facture" rows={lines} rowKey={(line) => line.id} columns={COLUMNS} />
              </Card>
            )}
            <Card title="Les encaissements" sub="Le statut vient du rapprochement bancaire et des notes de crédit, jamais d’une case cochée.">
              {allocations.length === 0 ? (
                <Empty>
                  Aucune ligne de banque n’est encore affectée sur cette facture. Elle se rapproche depuis <a href={urls.unallocated}>« À affecter »</a>.
                </Empty>
              ) : (
                <ul className="ui-bk-allocs">
                  {allocations.map((allocation) => (
                    <li key={allocation.id}>
                      <span>
                        {allocation.label}
                        <span className="ui-xp-sub">
                          {allocation.entry && (
                            <>
                              {' '}
                              <a href={allocation.entry.url}>Ligne du {allocation.entry.date}</a>
                            </>
                          )}
                          {allocation.team && ` · ${allocation.team}`}
                        </span>
                      </span>
                      <Money cents={allocation.cents} />
                    </li>
                  ))}
                </ul>
              )}
              {invoice.remainingCents !== null && <p className="ui-bk-rest">Reste dû : {formatCents(invoice.remainingCents)}</p>}
            </Card>
          </div>
          <div className="ui-stack">
            <Card title="Le document">
              {document ? (
                <div className="ui-stack">
                  <DocumentViewer url={document.url} viewer={document.viewer} name={document.name} short />
                  <p className="ui-body">
                    <a href={document.downloadUrl}>Télécharger {document.name}</a>
                  </p>
                </div>
              ) : (
                <Empty>Aucun PDF n’est joint à cette facture.</Empty>
              )}
            </Card>
            <Posting posting={posting} />
            {(posting.mode === 'on_payment' || sources.length > 0) && (
              <Card title="Ce qu’elle facture">
                {sources.length === 0 ? (
                  <Empty>Aucune réservation rattachée.</Empty>
                ) : (
                  <>
                    <ul className="ui-bk-allocs">
                      {sources.map((source) => (
                        <li key={source.id}>
                          <span>
                            {source.url ? <a href={source.url}>{source.label}</a> : source.label}
                            {source.dates && <span className="ui-xp-sub"> {source.dates}</span>}
                          </span>
                          <span className="ui-bk-inline">
                            {source.cents !== null && <Money cents={source.cents} />}
                            {source.detachUrl && (
                              <ActionButton
                                href={source.detachUrl}
                                method="delete"
                                variant="ghost"
                                small
                                icon="x"
                                iconOnly
                                confirm={{ title: `Détacher « ${source.label} » de cette facture ?`, text: 'La réservation retourne dans la file Facturation.', confirmLabel: 'Détacher' }}
                              >
                                Détacher
                              </ActionButton>
                            )}
                          </span>
                        </li>
                      ))}
                    </ul>
                    <p className="ui-hint">Une réservation ne se rattache qu’à une seule facture : elle ne peut pas partir deux fois.</p>
                  </>
                )}
                {attachSource && attachSource.options.length > 0 && (
                  <AttachChoice
                    label="Rattacher une autre réservation à facturer"
                    placeholder="Client ou date…"
                    options={attachSource.options}
                    url={attachSource.url}
                    data={(source) => ({ source, sales_invoice_id: attachSource.invoiceId })}
                  />
                )}
              </Card>
            )}
          </div>
        </div>
      </div>
    </>
  )
}

function Posting({ posting: { mode, entry } }: { posting: Props['posting'] }) {
  return (
    <Card title="Écriture comptable">
      {mode === 'on_payment' && <p className="ui-body">À l’encaissement : la recette arrive par la ventilation du séjour, il n’y a pas d’écriture de vente.</p>}
      {mode === 'pending' && <p className="ui-body">À l’émission, pas encore passée.</p>}
      {entry && mode !== 'on_payment' && (
        <>
          <p className="ui-body">
            {mode === 'attached' ? 'Écriture reprise : ' : 'Passée à l’émission : '}
            <a href={entry.url}>{entry.reference}</a>
          </p>
          {mode === 'attached' && <p className="ui-hint">Elle était déjà au grand livre : retirer la facture n’y touche pas.</p>}
        </>
      )}
    </Card>
  )
}

function facts(invoice: Props['invoice']): Fact[] {
  const { creditedInvoice, creditNotes, customer } = invoice
  return [
    ...(invoice.thirdParty ? [{ label: 'Client (tiers)', value: invoice.thirdParty }] : []),
    ...(customer ? [{ label: 'Client', value: <a href={customer.url}>{customer.name}</a> }] : []),
    { label: 'Émise le', value: invoice.issuedOn },
    { label: 'Structure', value: invoice.entity },
    ...(invoice.paymentReference ? [{ label: 'Communication', value: <Code>{invoice.paymentReference}</Code> }] : []),
    ...(creditedInvoice ? [{ label: 'Corrige', value: <CreditLink to={creditedInvoice} /> }] : []),
    ...(creditNotes.length > 0
      ? [{ label: 'Notes de crédit', value: creditNotes.map((note) => <div key={note.url}><CreditLink to={note} /> · {formatCents(note.cents)}</div>) }]
      : []),
    ...(invoice.notes ? [{ label: 'Notes', value: <span className="ui-bk-pre">{invoice.notes}</span> }] : []),
  ]
}

function CreditLink({ to }: { to: Linked }) {
  return (
    <Link className="ui-card-link" href={to.url}>
      {to.number}
    </Link>
  )
}

const COLUMNS: Column<Line>[] = [
  {
    key: 'label',
    label: 'Libellé',
    render: (line) => (
      <>
        <b>{line.label}</b>
        <div className="ui-xp-sub">{[line.account, line.team ?? 'sans pôle'].filter(Boolean).join(' · ')}</div>
      </>
    ),
  },
  { key: 'net', label: 'HTVA', align: 'right', render: (line) => <Money cents={line.netCents} /> },
  {
    key: 'vat',
    label: 'TVA',
    align: 'right',
    render: (line) => (
      <>
        <Money cents={line.vatCents} />
        <div className="ui-xp-sub">{line.vatRate} %</div>
      </>
    ),
  },
  { key: 'total', label: 'Total', align: 'right', mobile: 'aside', render: (line) => <Money cents={line.totalCents} strong /> },
]
