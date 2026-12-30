// Les rassemblements : ceux qui viennent, ceux qui ont eu lieu, par pôle.
// Rendu par `GatheringsController#index` (`Gatherings::ListProps`).
import { Head } from '@inertiajs/react'

import { Badge, Button, Dot, Empty, FilterBar, PageHeader, Pagination, Segmented, Status, Table, type Segment, type StatusKind } from '../../components/ui'

type Gathering = {
  id: number
  title: string
  url: string
  category: { name: string; color: string } | null
  teams: string[]
  moment: string
  month: string
  status: { kind: StatusKind; label: string }
  location: string | null
}

export type Props = {
  gatherings: Gathering[]
  views: Segment[]
  teams: Segment[]
  past: boolean
  page: number
  pages: number
  total: number
  perPage: number
  urls: { index: string; new: string; categories: string }
}

export default function Index({ gatherings, views, teams, past, page, pages, total, perPage, urls }: Props) {
  const shown = views.find((view) => view.current)?.href ?? urls.index
  const pageUrl = (wanted: number) => `${shown}${shown.includes('?') ? '&' : '?'}page=${wanted}`

  return (
    <>
      <Head title="Rassemblements" />
      <PageHeader
        title="Rassemblements"
        phrase={next(gatherings, past, page)}
        actions={
          <>
            <Button href={urls.categories}>Types</Button>
            <Button variant="primary" icon="plus" href={urls.new}>
              Nouveau rassemblement
            </Button>
          </>
        }
      />
      <div className="ui-stack">
        <FilterBar>
          <Segmented label="Quand" items={views} />
          {teams.length > 0 && <Segmented label="Pôle" items={teams} />}
        </FilterBar>
        <section className="ui-card ui-list-card" aria-label="Les rassemblements">
          <Table
            caption={past ? 'Les rassemblements passés' : 'Les rassemblements à venir'}
            rows={gatherings}
            rowKey={(gathering) => gathering.id}
            group={past ? undefined : (gathering) => gathering.month}
            empty={
              past ? (
                <Empty>Aucun rassemblement passé ici.</Empty>
              ) : (
                <Empty title="Rien de prévu" action={<Button href={urls.new}>Prévoir un rassemblement</Button>}>
                  Réunion, chantier, souper : le prochain s’affichera ici.
                </Empty>
              )
            }
            columns={[
              {
                key: 'title',
                label: 'Rassemblement',
                render: (gathering) => (
                  <>
                    <a href={gathering.url}>{gathering.title}</a>
                    {gathering.status.kind === 'pre' && <Status {...gathering.status} />}
                  </>
                ),
              },
              { key: 'moment', label: 'Quand', mobile: 'bare', render: (gathering) => gathering.moment },
              {
                key: 'category',
                label: 'Type',
                mobile: 'bare',
                render: ({ category }) =>
                  category && (
                    <span className="ui-nowrap">
                      <Dot color={category.color} />
                      {category.name}
                    </span>
                  ),
              },
              {
                key: 'teams',
                label: 'Pôles',
                mobile: 'bare',
                render: (gathering) =>
                  gathering.teams.length === 0 ? (
                    <span className="ui-muted">Transversal</span>
                  ) : (
                    <span className="ui-badges">
                      {gathering.teams.map((team) => (
                        <Badge key={team}>{team}</Badge>
                      ))}
                    </span>
                  ),
              },
              { key: 'location', label: 'Lieu', render: (gathering) => gathering.location ?? '—' },
            ]}
          />
        </section>
        <Pagination page={page} pages={pages} total={total} perPage={perPage} hrefFor={pageUrl} />
      </div>
    </>
  )
}

// « Le prochain : Conseil, ce jeudi de 9h à 12h. »
function next([first]: Gathering[], past: boolean, page: number) {
  if (past || page > 1 || !first) return undefined
  const opening = first.status.kind === 'pre' ? 'En ce moment' : 'Le prochain'
  return `${opening} : ${first.title}, ${first.moment.charAt(0).toLowerCase()}${first.moment.slice(1)}.`
}
