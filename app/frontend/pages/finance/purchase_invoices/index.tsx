// ACHATS : les factures reçues des fournisseurs, et où chacune en est. Rendu par
// `Finance::PurchaseInvoicesController#index`.
import { Head, Link } from '@inertiajs/react'

import { FilterForm } from '../../../components/finance/FilterForm'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import {
  Badge,
  Button,
  DateField,
  Empty,
  Icon,
  Money,
  Notice,
  PageHeader,
  SearchableSelect,
  Segmented,
  Stat,
  Stats,
  Status,
  Table,
  type Column,
  type Segment,
  type SelectOption,
  type StatusKind,
} from '../../../components/ui'
import { formatCents } from '../../../utils/money'
import { plural } from '../../../utils/plural'

type Invoice = {
  id: number
  url: string
  issuedOn: string
  due: { date: string; hint: string | null; late: boolean; soon: boolean } | null
  supplier: string
  number: string | null
  creditNote: boolean
  entity: string | null
  status: { kind: StatusKind; label: string }
  missingVat: boolean
  teams: string[]
  unallocatedCents: number
  totalCents: number
  doubleSignature: boolean
}

export type Props = {
  guide: GuideProps
  entities: Segment[]
  invoices: Invoice[]
  totals: { status: string; label: string; count: number; cents: number; current: boolean; url: string }[]
  sort: 'issued_on' | 'due_on'
  overdue: { count: number; cents: number }
  awaitingRefund: { count: number; cents: number; url: string } | null
  filters: { thirdPartyId: string; teamId: string; from: string; to: string }
  choices: { suppliers: SelectOption[]; teams: SelectOption[] }
  urls: { index: string; newInvoice: string | null; newCreditNote: string | null; archive: string | null }
}

// La date se lit de la plus récente à la plus ancienne, l'échéance de la plus
// pressante à la plus lointaine : un seul sens chacune.
function sortedBy(key: string): string {
  const query = new URLSearchParams(window.location.search)
  if (key === 'due_on') query.set('sort', key)
  else query.delete('sort')
  return `${window.location.pathname}${query.size ? `?${query}` : ''}`
}

export default function Index({ guide, entities, invoices, totals, sort, overdue, awaitingRefund, filters, choices, urls }: Props) {
  const values = { third_party_id: filters.thirdPartyId, team_id: filters.teamId, from: filters.from, to: filters.to }
  return (
    <>
      <Head title="Achats" />
      <PageHeader
        dense
        title="Achats"
        phrase="Les factures reçues des fournisseurs, et où chacune en est."
        actions={
          <>
            {urls.archive && (
              <Link className="ui-btn" href={urls.archive}>
                Factures d’avant Claudy
              </Link>
            )}
            {urls.newCreditNote && (
              <Link className="ui-btn" href={urls.newCreditNote}>
                <Icon name="plus" size={18} />
                Note de crédit
              </Link>
            )}
            {urls.newInvoice && (
              <Link className="ui-btn ui-btn-p" href={urls.newInvoice}>
                <Icon name="plus" size={18} />
                Nouvelle facture
              </Link>
            )}
          </>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <Stats label="Toutes les factures, par statut">
          {totals.map((total) => (
            <Stat key={total.status} label={total.label} value={formatCents(total.cents)} sub={plural(total.count, 'facture')} href={total.url} current={total.current} />
          ))}
        </Stats>
        {awaitingRefund && (
          <Notice title={`${plural(awaitingRefund.count, 'note de crédit', 'notes de crédit')} à rembourser`} action={<Button small href={awaitingRefund.url}>Les voir</Button>}>
            Les fournisseurs nous doivent {formatCents(awaitingRefund.cents)}. Leur virement se rapproche depuis « À affecter ».
          </Notice>
        )}
        <Segmented label="Structure" items={entities} />
        <FilterForm key={JSON.stringify(values)} label="Filtrer les factures" values={values}>
          {(draft, set) => (
            <>
              <SearchableSelect label="Fournisseur" clearable options={choices.suppliers} value={draft.third_party_id} placeholder="Tous" onChange={set('third_party_id')} />
              <SearchableSelect label="Pôle" clearable options={choices.teams} value={draft.team_id} placeholder="Tous" onChange={set('team_id')} />
              <DateField label="Du" value={draft.from} onChange={(event) => set('from')(event.target.value)} />
              <DateField label="Au" value={draft.to} onChange={(event) => set('to')(event.target.value)} />
            </>
          )}
        </FilterForm>
        {overdue.count > 0 && (
          <Notice
            tone="no"
            title={`${plural(overdue.count, 'facture')} dont l’échéance est passée`}
            action={
              sort !== 'due_on' && (
                <Link className="ui-btn ui-btn-s" href={sortedBy('due_on')} preserveScroll>
                  Trier par échéance
                </Link>
              )
            }
          >
            {formatCents(overdue.cents)} en tout.
          </Notice>
        )}
        <section className="ui-card ui-list-card" aria-label="Les factures">
          <Table
            caption="Les factures d’achat"
            rows={invoices}
            rowKey={(invoice) => invoice.id}
            columns={COLUMNS}
            sort={{ key: sort, direction: sort === 'due_on' ? 'asc' : 'desc', hrefFor: sortedBy }}
            empty={
              <Empty title="Aucune facture ne correspond" action={<Link className="ui-btn" href={urls.index}>Effacer les filtres</Link>}>
                {urls.newInvoice
                  ? 'Élargis les filtres, ou encode la première : le PDF, le fournisseur, le montant et la ventilation.'
                  : 'Élargis les filtres pour en voir plus.'}
              </Empty>
            }
          />
        </section>
      </div>
    </>
  )
}

const COLUMNS: Column<Invoice>[] = [
  {
    key: 'supplier',
    label: 'Fournisseur',
    render: (invoice) => (
      <>
        <Link className="ui-row-t" href={invoice.url}>
          {invoice.supplier}
        </Link>
        <div className="ui-xp-sub">
          {invoice.creditNote && 'Note de crédit · '}
          {invoice.number ?? 'sans numéro'}
          {invoice.entity && ` · ${invoice.entity}`}
        </div>
      </>
    ),
  },
  { key: 'issued', label: 'Date', sortKey: 'issued_on', render: (invoice) => invoice.issuedOn },
  { key: 'due', label: 'Échéance', sortKey: 'due_on', render: (invoice) => <Due due={invoice.due} /> },
  {
    key: 'status',
    label: 'Statut',
    render: (invoice) => (
      <>
        <Status {...invoice.status} />
        {invoice.missingVat && (
          <div title="Le fournisseur n’a pas de numéro de TVA">
            <Badge tone="yellow">TVA manquante</Badge>
          </div>
        )}
      </>
    ),
  },
  {
    key: 'allocation',
    label: 'Ventilation',
    render: (invoice) =>
      invoice.unallocatedCents !== 0 ? <Status kind="todo" label={`Reste ${formatCents(invoice.unallocatedCents)}`} /> : invoice.teams.join(', ') || <span className="ui-muted">Sans pôle</span>,
  },
  {
    key: 'total',
    label: 'Total',
    align: 'right',
    mobile: 'aside',
    render: (invoice) => (
      <>
        <Money cents={invoice.totalCents} strong />
        {invoice.doubleSignature && <div className="ui-xp-sub">double signature</div>}
      </>
    ),
  },
]

function Due({ due }: { due: Invoice['due'] }) {
  if (!due) return <>—</>
  return (
    <>
      {due.date}
      {due.hint && (due.late || due.soon ? <div><Status kind={due.late ? 'no' : 'todo'} label={due.hint} /></div> : <div className="ui-xp-sub">{due.hint}</div>)}
    </>
  )
}
