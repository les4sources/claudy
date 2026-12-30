// LA FICHE D'UNE FACTURE D'ACHAT : où elle en est, ce qui est payé, sa
// ventilation, sa pièce, et ce qu'on peut en faire maintenant. Rendu par
// `Finance::PurchaseInvoicesController#show`.
import { Head, Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { CommentThread, type ThreadProps } from '../../../components/comments/CommentThread'
import { DocumentViewer } from '../../../components/finance/DocumentViewer'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { NextSteps, PaidByMember } from '../../../components/purchase_invoices/NextSteps'
import { Payment } from '../../../components/purchase_invoices/Payment'
import type { InvoiceSheet } from '../../../components/purchase_invoices/sheet'
import {
  Badge,
  Button,
  Card,
  Code,
  Disclosure,
  Empty,
  Facts,
  FileField,
  Icon,
  Money,
  Notice,
  PageHeader,
  Status,
  Table,
  type Column,
  type Fact,
} from '../../../components/ui'
import { formatCents } from '../../../utils/money'

export type Props = InvoiceSheet & {
  guide: GuideProps
  // `null` pour qui ne lit que la comptabilité d’une structure.
  thread: ThreadProps | null
  // La facture qui a déjà la pièce qu'on vient de déposer.
  existing: { label: string; url: string } | null
}

export default function Show({ guide, thread, existing, ...sheet }: Props) {
  const { invoice, alerts, journalEntry, member, versions, editor, reader, urls } = sheet
  return (
    <>
      <Head title={invoice.title} />
      <PageHeader
        dense
        crumbs={[...(editor || reader ? [{ label: 'Achats', href: urls.index }] : []), { label: invoice.title }]}
        title={invoice.title}
        tags={
          <>
            <Status {...invoice.status} />
            {alerts.missingVat && <Badge tone="yellow">TVA manquante</Badge>}
          </>
        }
        phrase={formatCents(invoice.totalCents)}
        actions={
          editor && (
            <>
              {urls.recurring && (
                <Button icon="cycle" href={urls.recurring}>
                  Cette charge revient
                </Button>
              )}
              {invoice.editable && (
                <Link className="ui-btn" href={urls.edit}>
                  <Icon name="pencil" size={18} />
                  Modifier
                </Link>
              )}
            </>
          )
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <Alerts sheet={sheet} existing={existing} />
        <div className="ui-bk-split">
          <div className="ui-stack">
            <Card title={invoice.creditNote ? 'La note de crédit' : 'La facture'}>
              <Facts items={facts(sheet)} />
            </Card>
            <Payment sheet={sheet} />
            <Lines sheet={sheet} />
            {journalEntry && (
              <Card title="Écriture comptable">
                <p className="ui-body">
                  {editor || reader ? <a href={journalEntry.url}>{journalEntry.reference}</a> : journalEntry.reference}, au journal des achats, du {journalEntry.date}.
                </p>
                <p className="ui-hint">Passée le {journalEntry.postedOn}. Pour la défaire, on contre-passe : on ne réécrit pas.</p>
              </Card>
            )}
          </div>
          <div className="ui-stack">
            {!reader && <NextSteps sheet={sheet} />}
            <Document sheet={sheet} />
            {editor && member && <PaidByMember member={member} url={urls.paidByMember} />}
            {versions.length > 0 && (
              <Card title="Historique">
                <ul className="ui-bk-allocs">
                  {versions.map((version) => (
                    <li key={version.id}>
                      <span>
                        {version.label} le {version.at}
                        {version.status && ` · ${version.status}`}
                      </span>
                      <span className="ui-xp-sub">{version.author}</span>
                    </li>
                  ))}
                </ul>
              </Card>
            )}
          </div>
        </div>
        {thread && <CommentThread thread={thread} />}
      </div>
    </>
  )
}

function Alerts({ sheet: { alerts }, existing }: { sheet: InvoiceSheet; existing: Props['existing'] }) {
  const { doubleSignatureCents, disputed, duplicates, validated } = alerts
  return (
    <>
      {existing && (
        <Notice tone="todo">
          La pièce est déjà sur <a href={existing.url}>{existing.label}</a>.
        </Notice>
      )}
      {doubleSignatureCents !== null && (
        <Notice tone="todo" title="Double signature Triodos requise">
          Au-delà de {formatCents(doubleSignatureCents)}, la banque demande deux signatures pour exécuter le virement.
        </Notice>
      )}
      {disputed && (
        <Notice tone="no" title="Facture contestée">
          {disputed.reason}
          {disputed.by && ` (${disputed.by})`}
        </Notice>
      )}
      {duplicates.length > 0 && (
        <Notice tone="todo" title="Doublon probable">
          {duplicates.map((other, index) => (
            <span key={other.id}>
              {index > 0 && ', '}
              <a href={other.url}>
                Facture #{other.id}
                {other.number && ` n° ${other.number}`}
              </a>{' '}
              ({other.status}, {other.reason})
            </span>
          ))}
          . Si c’est la même pièce, défais celle-ci et conteste-la comme doublon.
        </Notice>
      )}
      {validated && (
        <Notice tone="ok">
          Validée{validated.by && ` par ${validated.by}`} le {validated.at}.
        </Notice>
      )}
    </>
  )
}

function facts({ invoice }: InvoiceSheet): Fact[] {
  const { settled, creditedInvoice, creditNotes } = invoice
  return [
    { label: 'Fournisseur', value: invoice.supplier },
    { label: 'Numéro', value: invoice.number },
    { label: 'Structure', value: invoice.entity },
    { label: 'Date', value: invoice.issuedOn },
    ...(invoice.creditNote ? [] : [{ label: 'Échéance', value: invoice.dueOn }]),
    ...(invoice.paymentReference ? [{ label: 'Communication', value: <Code>{invoice.paymentReference}</Code> }] : []),
    ...(settled ? [{ label: 'Règlement', value: settled.via === 'direct_debit' ? `Domiciliée : prélèvement prévu le ${settled.on}` : `Déjà réglée ${settled.label} le ${settled.on}` }] : []),
    ...(creditedInvoice
      ? [
          {
            label: 'Corrige',
            value: (
              <>
                <Link className="ui-card-link" href={creditedInvoice.url}>
                  la facture {creditedInvoice.name}
                </Link>{' '}
                du {creditedInvoice.date}
              </>
            ),
          },
        ]
      : []),
    ...(creditNotes.length > 0
      ? [
          {
            label: creditNotes.length > 1 ? 'Notes de crédit' : 'Note de crédit',
            value: creditNotes.map((note) => (
              <div key={note.url}>
                <Link className="ui-card-link" href={note.url}>
                  {note.name}
                </Link>{' '}
                · {formatCents(note.cents)} · {note.status}
              </div>
            )),
          },
        ]
      : []),
    ...(invoice.notes ? [{ label: 'Notes', value: <span className="ui-bk-pre">{invoice.notes}</span> }] : []),
  ]
}

type Line = InvoiceSheet['lines']['rows'][number]

const COLUMNS: Column<Line>[] = [
  {
    key: 'account',
    label: 'Compte',
    render: (line) => (
      <>
        <b>{line.account}</b>
        {line.label && <div className="ui-xp-sub">{line.label}</div>}
      </>
    ),
  },
  { key: 'team', label: 'Pôle', render: (line) => line.team ?? <span className="ui-muted">Sans pôle</span> },
  {
    key: 'amount',
    label: 'Montant',
    align: 'right',
    mobile: 'aside',
    render: (line) => (
      <>
        <Money cents={line.amountCents} />
        {line.vatRate !== null && (
          <div className="ui-xp-sub">
            {formatCents(line.netCents)} HTVA + TVA {line.vatRate} %
          </div>
        )}
      </>
    ),
  },
]

function Lines({ sheet: { lines } }: { sheet: InvoiceSheet }) {
  return (
    <Card title="Ventilation">
      <Table
        caption="La ventilation de la facture"
        rows={lines.rows}
        rowKey={(line) => line.id}
        columns={COLUMNS}
        totals={{ label: 'Total ventilé', values: { amount: <Money cents={lines.cents} strong /> } }}
        empty={<Empty title="Aucune ligne">La facture ne peut pas quitter « À traiter » sans ventilation.</Empty>}
      />
      {lines.rows.length > 0 && lines.missingCents !== 0 && <p className="ui-bk-rest">Il reste {formatCents(lines.missingCents)} à ventiler.</p>}
    </Card>
  )
}

// La pièce se remplace quel que soit le statut : ce n'est pas une donnée
// comptable, et une facture comptabilisée ne passe plus par « Modifier ».
function Document({ sheet: { document, invoice, editor, urls } }: { sheet: InvoiceSheet }) {
  return (
    <Card title="Pièce justificative">
      <div className="ui-stack">
        {document?.viewer && <DocumentViewer url={document.url} viewer={document.viewer} name={document.name} short />}
        {document && (
          <p className="ui-body">
            {!document.viewer && `Pièce au format ${document.format}, sans aperçu : `}
            <a href={document.url} target="_blank" rel="noopener">
              {document.name}
            </a>
          </p>
        )}
        {!document && <Empty>Aucune pièce déposée.</Empty>}
        {editor && (
          <Disclosure summary={document ? 'Remplacer la pièce' : 'Déposer la pièce'} open={!document}>
            <ReplaceDocument key={document?.url} url={urls.replaceDocument} label={document ? 'Remplacer la pièce' : 'Déposer la pièce'} frozen={invoice.frozen} />
          </Disclosure>
        )}
      </div>
    </Card>
  )
}

function ReplaceDocument({ url, label, frozen }: { url: string; label: string; frozen: boolean }) {
  const form = useForm({ file: null as File | null })
  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform(({ file }) => ({ purchase_invoice: { document: file } }) as never)
    form.post(url, { preserveScroll: true })
  }
  return (
    <form className="ui-form" onSubmit={submit}>
      <FileField
        label="Le fichier"
        accept="application/pdf,image/*"
        hint={frozen ? 'La facture reste comptabilisée : seule la pièce change, l’écriture ne bouge pas.' : 'Un PDF ou une photo.'}
        onFiles={(files) => form.setData('file', files[0] ?? null)}
      />
      <div className="ui-form-act">
        <Button type="submit" loading={form.processing} disabled={!form.data.file}>
          {label}
        </Button>
      </div>
    </form>
  )
}
