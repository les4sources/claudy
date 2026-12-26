// Les actions archivées d'un membre, tous cycles confondus.
// Rendu par `OrganisationController#archives` (`Cycles::MemberProps`).
import { Head } from '@inertiajs/react'

import { CategoryBadge, hoursText, plural } from '../../components/cycles/parts'
import type { ActionRow } from '../../components/cycles/types'
import { ActionButton, Button, Empty, FilterBar, PageHeader, Pagination, SearchableSelect, SearchFilter, Table, visitWithParam, type SelectOption } from '../../components/ui'

// `frozen` : son cycle est clos, elle ne bouge plus.
type Archived = ActionRow & { url: string; cycle: string | null; archivedOn: string; frozen: boolean }

export type Props = {
  human: { id: number; name: string }
  actions: Archived[]
  filters: { q: string; category: string; cycleId: string }
  categories: SelectOption[]
  cycles: SelectOption[]
  archivesCount: number
  total: number
  page: number
  pages: number
  perPage: number
  urls: { home: string; member: string; index: string }
}

export default function Archives({ human, actions, filters, categories, cycles, archivesCount, total, page, pages, perPage, urls }: Props) {
  const filtered = Boolean(filters.q || filters.category || filters.cycleId)
  const pageHref = (wanted: number) => {
    const params = new URLSearchParams()
    if (filters.q) params.set('q', filters.q)
    if (filters.category) params.set('category', filters.category)
    if (filters.cycleId) params.set('cycle_id', filters.cycleId)
    if (wanted > 1) params.set('page', String(wanted))
    return params.size > 0 ? `${urls.index}?${params}` : urls.index
  }
  return (
    <>
      <Head title={`Archives de ${human.name}`} />
      <PageHeader
        crumbs={[{ label: 'Cycles', href: urls.home }, { label: human.name, href: urls.member }, { label: 'Archives' }]}
        title="Archives"
        phrase={archivesCount > 0 ? `${plural(archivesCount, 'action archivée', 'actions archivées')}.` : undefined}
      />
      <div className="ui-stack">
        <FilterBar>
          <SearchFilter value={filters.q} label="Chercher une action" placeholder="Un mot de l’action…" />
          <SearchableSelect label="Cycle" hideLabel clearable placeholder="Tous les cycles" options={cycles} value={filters.cycleId} onChange={(value) => visitWithParam('cycle_id', value)} />
          <SearchableSelect label="Catégorie" hideLabel clearable placeholder="Toutes les catégories" options={categories} value={filters.category} onChange={(value) => visitWithParam('category', value)} />
        </FilterBar>
        <section className="ui-card ui-list-card" aria-label="Les actions archivées">
          <Table
            caption="Les actions archivées"
            rows={actions}
            rowKey={(action) => action.id}
            empty={
              filtered ? (
                <Empty title="Rien pour ce filtre" action={<Button href={urls.index}>Tout effacer</Button>}>
                  Essaie un autre mot, un autre cycle ou une autre catégorie.
                </Empty>
              ) : (
                <Empty title="Aucune action archivée">Ce que tu archives depuis un cycle arrive ici.</Empty>
              )
            }
            columns={[
              { key: 'label', label: 'Action', render: (action) => action.label },
              { key: 'category', label: 'Catégorie', mobile: 'bare', render: (action) => <CategoryBadge action={action} /> },
              { key: 'cycle', label: 'Cycle', render: (action) => action.cycle ?? '—' },
              { key: 'hours', label: 'Heures', render: (action) => hoursText(action) ?? '—' },
              { key: 'archived', label: 'Archivée le', render: (action) => action.archivedOn },
              {
                key: 'actions',
                label: 'Gestes',
                actions: true,
                align: 'right',
                render: (action) =>
                  !action.frozen && (
                    <span className="cy-act">
                      <ActionButton iconOnly small icon="undo" method="patch" href={`${action.url}/unarchive`}>
                        {`Remettre « ${action.label} » dans son cycle`}
                      </ActionButton>
                      <ActionButton iconOnly small icon="trash" method="delete" href={action.url} confirm={{ title: 'Supprimer cette action ?', text: `« ${action.label} » disparaît aussi du bilan de son cycle.`, confirmLabel: 'Supprimer', danger: true }}>
                        {`Supprimer « ${action.label} »`}
                      </ActionButton>
                    </span>
                  ),
              },
            ]}
          />
        </section>
        <Pagination page={page} pages={pages} total={total} perPage={perPage} hrefFor={pageHref} />
      </div>
    </>
  )
}
