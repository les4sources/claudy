// Les événements. Rendu par `EventsController#index` (`Settings::EventProps`).
import { formatNumber } from '../../components/reports/scale'
import { RecordList } from '../../components/settings/RecordList'
import { Button, Dot, Money, Segmented, type Segment } from '../../components/ui'

export type EventCategory = { name: string; color: string; url: string }

type EventRow = {
  id: number
  name: string
  url: string
  moment: string
  category: EventCategory | null
  signupUrl: string | null
  // Sa page sur les4sources.be.
  webPageUrl: string | null
  attendees: number | null
  salesCents: number | null
}

// Les visiteurs de chaque page web, selon Plausible ; ils arrivent après la page.
type Visits = { data: { id: number; visitors: number }[] | null; error: string | null }

export default function Index({ events, visits, states, urls }: { events: EventRow[]; visits?: Visits; states: Segment[]; urls: { new: string; categories: string } }) {
  const visitors = (id: number) => visits?.data?.find((row) => row.id === id)?.visitors
  return (
    <RecordList
      title="Événements"
      phrase="Fêtes, stages, projections : ce qui se prépare, et ce que reçoit sa page web."
      newLabel="Nouvel événement"
      newUrl={urls.new}
      actions={<Button href={urls.categories}>Types d’événements</Button>}
      filters={<Segmented label="Quels événements" items={states} />}
      rows={events}
      empty="Aucun événement ici."
      columns={[
        {
          key: 'name',
          label: 'Nom',
          render: ({ name, url, signupUrl }) => (
            <span className="ui-set-who">
              <a href={url}>{name}</a>
              {signupUrl && (
                <small>
                  <a href={signupUrl} target="_blank" rel="noopener">
                    Page d’inscription
                  </a>
                </small>
              )}
            </span>
          ),
        },
        { key: 'moment', label: 'Quand', render: ({ moment }) => moment },
        {
          key: 'category',
          label: 'Type',
          render: ({ category }) =>
            category && (
              <span className="ui-ev-cat">
                <Dot color={category.color} />
                {category.name}
              </span>
            ),
        },
        {
          key: 'visits',
          label: 'Visiteurs web',
          align: 'right',
          render: ({ id, webPageUrl }) =>
            webPageUrl && (
              <a href={webPageUrl} target="_blank" rel="noopener" title={visits?.error ?? 'Ouvrir la page web'}>
                {visits?.error ? 'Page' : formatCount(visitors(id))}
              </a>
            ),
        },
        { key: 'attendees', label: 'Participants', align: 'right', render: ({ attendees }) => attendees },
        { key: 'sales', label: 'Ventes', align: 'right', mobile: 'aside', render: ({ salesCents }) => salesCents !== null && <Money cents={salesCents} /> },
      ]}
    />
  )
}

const formatCount = (count?: number) => (count === undefined ? '…' : formatNumber(count))
