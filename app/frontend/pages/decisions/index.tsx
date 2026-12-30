// Le registre des décisions : ce que le collectif a tranché, du plus récent au
// plus ancien. Rendu par `DecisionsController#index` (`Decisions::PageProps`).
import { Head } from '@inertiajs/react'

import type { Decision } from '../../components/decisions/types'
import { Avatar, Button, Empty, FilterBar, PageHeader, Pagination, SearchFilter } from '../../components/ui'

export type Props = {
  query: string
  decisions: Decision[]
  page: number
  pages: number
  total: number
  perPage: number
  urls: { cycles: string; index: string; new: string }
}

export default function Index({ query, decisions, page, pages, total, perPage, urls }: Props) {
  const pageUrl = (wanted: number) => `${urls.index}?${new URLSearchParams({ ...(query && { q: query }), page: String(wanted) })}`
  return (
    <>
      <Head title="Registre des décisions" />
      <PageHeader
        crumbs={[{ label: 'Cycles', href: urls.cycles }, { label: 'Registre des décisions' }]}
        title="Registre des décisions"
        phrase={total > 0 && `${total} décision${total > 1 ? 's' : ''}${query ? ' pour cette recherche' : ''}.`}
        actions={
          <Button variant="primary" icon="plus" href={urls.new}>
            Consigner une décision
          </Button>
        }
      />
      <div className="ui-stack">
        <FilterBar>
          <SearchFilter value={query} label="Chercher une décision" placeholder="Un mot du titre, du résumé, du détail…" />
        </FilterBar>
        {decisions.length === 0 && query && <Empty title="Aucune décision trouvée">Essaie avec un autre mot.</Empty>}
        {decisions.length === 0 && !query && <Empty title="Aucune décision consignée">La première prise en réunion ouvrira le registre.</Empty>}
        {decisions.length > 0 && (
          <ul className="ui-decs">
            {decisions.map((decision) => (
              <li key={decision.id} className="ui-card ui-dec">
                <h2 className="ui-dec-t">
                  <a href={decision.url}>{decision.title}</a>
                </h2>
                <p>{decision.summary}</p>
                {decision.excerpt && <p className="ui-dec-x">{decision.excerpt}</p>}
                <p className="ui-dec-m">
                  {decision.recordedBy && <Avatar person={decision.recordedBy} small />}
                  <span>
                    {decision.takenAt}
                    {decision.recordedBy && ` · consignée par ${decision.recordedBy.name}`}
                  </span>
                  {decision.gathering && <a href={decision.gathering.url}>{decision.gathering.name}</a>}
                  {decision.project && <a href={decision.project.url}>{decision.project.name}</a>}
                </p>
              </li>
            ))}
          </ul>
        )}
        <Pagination page={page} pages={pages} total={total} perPage={perPage} hrefFor={pageUrl} />
      </div>
    </>
  )
}
