// TIERS : ceux à qui on doit et ceux qui nous doivent. Rendu par
// `Finance::ThirdPartiesController#index`.
import { Head, Link } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import {
  ActionButton,
  Badge,
  Code,
  Empty,
  FilterBar,
  PageHeader,
  SearchableSelect,
  SearchFilter,
  Status,
  Table,
  visitWithParam,
  type Column,
  type SelectOption,
} from '../../../components/ui'

type ThirdParty = {
  id: number
  name: string
  code: string
  kind: string
  iban: string | null
  vatNumber: string | null
  email: string | null
  linkedTo: string | null
  active: boolean
  urls: { edit: string; toggle: string }
}

export type Props = {
  guide: GuideProps
  thirdParties: ThirdParty[]
  filters: { q: string; kind: string; active: string }
  kinds: SelectOption[]
  urls: { index: string; new: string }
}

export default function Index({ guide, thirdParties, filters, kinds, urls }: Props) {
  return (
    <>
      <Head title="Tiers" />
      <PageHeader
        dense
        title="Tiers"
        phrase="Un tiers, c’est celui à qui on doit ou qui nous doit."
        actions={
          <Link className="ui-btn ui-btn-p" href={urls.new}>
            Nouveau tiers
          </Link>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <FilterBar>
          <SearchFilter value={filters.q} label="Chercher un tiers" placeholder="Nom ou code…" />
          <SearchableSelect label="Type" clearable options={kinds} value={filters.kind} placeholder="Tous les types" onChange={(value) => visitWithParam('kind', value)} />
          <SearchableSelect
            label="Statut"
            clearable
            options={[{ value: 'all', label: 'Actifs et inactifs' }]}
            value={filters.active}
            placeholder="Actifs seulement"
            onChange={(value) => visitWithParam('active', value)}
          />
        </FilterBar>
        <section className="ui-card ui-list-card" aria-label="Les tiers">
          <Table
            caption="Les tiers"
            rows={thirdParties}
            rowKey={(row) => row.id}
            columns={COLUMNS}
            empty={<Empty title="Aucun tiers ne correspond">Élargis la recherche, ou crée le tiers manquant.</Empty>}
          />
        </section>
        <p className="ui-hint">On ne supprime pas un tiers, des écritures le portent. Désactivé, il quitte les listes de saisie.</p>
      </div>
    </>
  )
}

const COLUMNS: Column<ThirdParty>[] = [
  {
    key: 'name',
    label: 'Tiers',
    render: (row) => (
      <>
        <Link className="ui-row-t" href={row.urls.edit}>
          {row.name}
        </Link>
        <div>
          <Code>{row.code}</Code>
        </div>
      </>
    ),
  },
  { key: 'kind', label: 'Type', render: (row) => <Badge>{row.kind}</Badge> },
  {
    key: 'contact',
    label: 'Coordonnées',
    render: (row) => (
      <>
        {row.iban && <div>{row.iban}</div>}
        {row.vatNumber ? <div>{row.vatNumber}</div> : <Status kind="todo" label="Pas de n° de TVA" />}
        {row.email && <small className="ui-xp-sub">{row.email}</small>}
      </>
    ),
  },
  { key: 'linked', label: 'Rattachement', render: (row) => row.linkedTo ?? '—' },
  { key: 'active', label: 'Statut', render: (row) => (row.active ? <Status kind="ok" label="Actif" /> : <Status kind="off" label="Inactif" />) },
  {
    key: 'actions',
    label: 'Gestes',
    align: 'right',
    actions: true,
    render: (row) =>
      row.active ? (
        <ActionButton
          small
          variant="ghost"
          method="patch"
          href={row.urls.toggle}
          confirm={{ title: `Désactiver « ${row.name} » ?`, text: 'Il quitte les listes de saisie. Tu pourras le réactiver.', confirmLabel: 'Désactiver' }}
        >
          Désactiver
        </ActionButton>
      ) : (
        <ActionButton small variant="ghost" method="patch" href={row.urls.toggle}>
          Réactiver
        </ActionButton>
      ),
  },
]
