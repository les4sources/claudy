// VENTES : les factures émises dans OkiOki, et ce qu'il en reste à encaisser.
// Rendu par `Finance::SalesInvoicesController#index`.
import { Head, Link } from '@inertiajs/react'

import { FilterForm } from '../../../components/finance/FilterForm'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import {
  DateField,
  Empty,
  Icon,
  Money,
  PageHeader,
  SearchableSelect,
  Segmented,
  Stat,
  Stats,
  Status,
  Table,
  TextField,
  type Column,
  type Segment,
  type SelectOption,
  type StatusKind,
} from '../../../components/ui'
import { formatCents } from '../../../utils/money'

type Invoice = {
  id: number
  url: string
  number: string
  creditNote: boolean
  issuedOn: string
  entity: string
  customer: string | null
  sources: string[]
  totalCents: number
  remainingCents: number | null
  status: { kind: StatusKind; label: string }
  paidOn: string | null
}

export type Props = {
  guide: GuideProps
  entities: Segment[]
  invoices: Invoice[]
  totals: { count: number; invoicedCents: number; unpaidCents: number }
  filters: { status: string; type: string; thirdPartyId: string; from: string; to: string; q: string }
  choices: Record<'statuses' | 'kinds' | 'thirdParties', SelectOption[]>
  urls: Record<'index' | 'newInvoice' | 'newCreditNote' | 'attachable' | 'invoicing', string> & { archive: string | null }
}

export default function Index({ guide, entities, invoices, totals, filters, choices, urls }: Props) {
  const { thirdPartyId, ...rest } = filters
  const values = { ...rest, third_party_id: thirdPartyId }
  return (
    <>
      <Head title="Ventes" />
      <PageHeader
        dense
        title="Ventes"
        phrase="Les factures émises dans OkiOki, et ce qu’il en reste à encaisser."
        actions={
          <>
            {urls.archive && (
              <Link className="ui-btn" href={urls.archive}>
                Factures d’avant Claudy
              </Link>
            )}
            <Link className="ui-btn" href={urls.newCreditNote}>
              <Icon name="plus" size={18} />
              Note de crédit
            </Link>
            <Link className="ui-btn ui-btn-p" href={urls.newInvoice}>
              <Icon name="plus" size={18} />
              Nouvelle facture
            </Link>
          </>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <Stats label="Les factures de ce filtre">
          <Stat label="Factures" value={totals.count} />
          <Stat label="Total facturé" value={formatCents(totals.invoicedCents)} sub="Notes de crédit déduites" />
          <Stat label="Reste à encaisser" value={formatCents(totals.unpaidCents)} />
        </Stats>
        <Segmented label="Structure" items={entities} />
        <FilterForm key={JSON.stringify(values)} label="Filtrer les factures" values={values}>
          {(draft, set) => (
            <>
              <SearchableSelect label="Client" clearable options={choices.thirdParties} value={draft.third_party_id} placeholder="Tous" onChange={set('third_party_id')} />
              <SearchableSelect label="Statut" clearable options={choices.statuses} value={draft.status} placeholder="Tous" onChange={set('status')} />
              <SearchableSelect label="Type" clearable options={choices.kinds} value={draft.type} placeholder="Tous" onChange={set('type')} />
              <DateField label="Du" value={draft.from} onChange={(event) => set('from')(event.target.value)} />
              <DateField label="Au" value={draft.to} onChange={(event) => set('to')(event.target.value)} />
              <TextField label="Numéro" value={draft.q} placeholder="2026-" autoComplete="off" onChange={(event) => set('q')(event.target.value)} />
            </>
          )}
        </FilterForm>
        <section className="ui-card ui-list-card" aria-label="Les factures">
          <Table
            caption="Les factures de vente"
            rows={invoices}
            rowKey={(invoice) => invoice.id}
            columns={COLUMNS}
            empty={
              <Empty title="Aucune facture ne correspond" action={<Link className="ui-btn" href={urls.index}>Effacer les filtres</Link>}>
                La facture d’un séjour s’enregistre depuis la file Facturation, toute autre avec « Nouvelle facture ».
              </Empty>
            }
          />
        </section>
        <p className="ui-body">
          La facture d’un séjour s’enregistre depuis <a href={urls.invoicing}>la file Facturation</a>. Des écritures de vente déjà au grand livre ?{' '}
          <Link className="ui-card-link" href={urls.attachable}>
            Les rattacher
          </Link>
        </p>
      </div>
    </>
  )
}

const COLUMNS: Column<Invoice>[] = [
  {
    key: 'number',
    label: 'Numéro',
    render: (invoice) => (
      <>
        <Link className="ui-row-t" href={invoice.url}>
          {invoice.number}
        </Link>
        {invoice.creditNote && <div className="ui-xp-sub">Note de crédit</div>}
      </>
    ),
  },
  { key: 'issued', label: 'Date', render: (invoice) => invoice.issuedOn },
  {
    key: 'customer',
    label: 'Client',
    render: (invoice) => (
      <>
        {invoice.customer ?? '—'}
        <div className="ui-xp-sub">{[invoice.entity, ...(invoice.sources.length > 1 ? [`${invoice.sources.length} réservations`] : invoice.sources.filter((source) => source !== invoice.customer))].join(' · ')}</div>
      </>
    ),
  },
  {
    key: 'status',
    label: 'Statut',
    render: (invoice) => (
      <>
        <Status {...invoice.status} />
        {invoice.paidOn && <div className="ui-xp-sub">le {invoice.paidOn}</div>}
      </>
    ),
  },
  { key: 'remaining', label: 'Reste dû', align: 'right', render: (invoice) => (invoice.remainingCents === null ? '—' : <Money cents={invoice.remainingCents} />) },
  { key: 'total', label: 'Montant', align: 'right', mobile: 'aside', render: (invoice) => <Money cents={invoice.totalCents} strong /> },
]
