// NOTES DE FRAIS ET DE MISSION, vues de la compta : tout ce que les membres ont
// avancé, où chacune en est, ce qui reste à payer. Rendu par
// `Finance::ExpenseReportsController#index`.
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
  type Column,
  type Segment,
  type SelectOption,
  type StatusKind,
} from '../../../components/ui'
import { formatCents } from '../../../utils/money'

type Report = {
  id: number
  title: string
  kind: string
  beneficiary: string | null
  entity: string | null
  submittedOn: string | null
  amountCents: number
  lines: string
  status: { kind: StatusKind; label: string }
  url: string
}

export type Props = {
  guide: GuideProps
  entities: Segment[]
  reports: Report[]
  totals: { count: number; cents: number; toPayCents: number }
  filters: { status: string; kind: string; humanId: string; from: string; to: string }
  choices: { statuses: SelectOption[]; kinds: SelectOption[]; humans: SelectOption[] }
  urls: { index: string; newExpenses: string; newMileage: string }
}

export default function Index({ guide, entities, reports, totals, filters, choices, urls }: Props) {
  const { status, kind, humanId, from, to } = filters
  const values = { status, kind, human_id: humanId, from, to }
  return (
    <>
      <Head title="Notes de frais" />
      <PageHeader
        dense
        title="Notes de frais"
        phrase="Ce qu’une personne a avancé pour la maison, ou les kilomètres qu’elle a parcourus."
        actions={
          <>
            <Link className="ui-btn" href={urls.newMileage}>
              <Icon name="plus" size={18} />
              Note de mission
            </Link>
            <Link className="ui-btn ui-btn-p" href={urls.newExpenses}>
              <Icon name="plus" size={18} />
              Note de frais
            </Link>
          </>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <Segmented label="Structure" items={entities} />
        <Stats label="Les notes affichées">
          <Stat label="Notes affichées" value={totals.count} />
          <Stat label="Montant total" value={formatCents(totals.cents)} />
          <Stat label="Reste à payer" value={formatCents(totals.toPayCents)} sub="Traitées, pas encore remboursées" />
        </Stats>
        <FilterForm key={JSON.stringify(values)} label="Filtrer les notes" values={values}>
          {(draft, set) => (
            <>
              <SearchableSelect label="Personne" clearable options={choices.humans} value={draft.human_id} placeholder="Toutes" onChange={set('human_id')} />
              <SearchableSelect label="Statut" clearable options={choices.statuses} value={draft.status} placeholder="Tous" onChange={set('status')} />
              <SearchableSelect label="Type" clearable options={choices.kinds} value={draft.kind} placeholder="Tous" onChange={set('kind')} />
              <DateField label="Remise du" value={draft.from} onChange={(event) => set('from')(event.target.value)} />
              <DateField label="Au" value={draft.to} onChange={(event) => set('to')(event.target.value)} />
            </>
          )}
        </FilterForm>
        <section className="ui-card ui-list-card" aria-label="Les notes">
          <Table
            caption="Les notes de frais"
            rows={reports}
            rowKey={(report) => report.id}
            columns={COLUMNS}
            empty={
              <Empty title="Aucune note ne correspond" action={<Link className="ui-btn" href={urls.index}>Effacer les filtres</Link>}>
                Élargis les filtres, ou encode la feuille qui est sur le bureau.
              </Empty>
            }
          />
        </section>
      </div>
    </>
  )
}

const COLUMNS: Column<Report>[] = [
  {
    key: 'title',
    label: 'Pièce',
    render: (report) => (
      <>
        <Link className="ui-row-t" href={report.url}>
          {report.title}
        </Link>
        <div className="ui-xp-sub">{report.kind}</div>
      </>
    ),
  },
  { key: 'beneficiary', label: 'Bénéficiaire', render: (report) => report.beneficiary ?? '—' },
  { key: 'entity', label: 'Structure', render: (report) => report.entity ?? '—' },
  { key: 'submitted', label: 'Remise le', render: (report) => report.submittedOn ?? '—' },
  { key: 'status', label: 'Statut', render: (report) => <Status {...report.status} /> },
  {
    key: 'amount',
    label: 'Montant',
    align: 'right',
    mobile: 'aside',
    render: (report) => (
      <>
        <Money cents={report.amountCents} strong />
        <div className="ui-xp-sub">{report.lines}</div>
      </>
    ),
  },
]
