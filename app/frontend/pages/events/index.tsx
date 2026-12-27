// Les événements. Rendu par `EventsController#index` (`Settings::EventProps`).
import { RecordList } from '../../components/settings/RecordList'
import { Button, Dot, Money, Segmented, Status, type Segment } from '../../components/ui'

export type EventCategory = { name: string; color: string; url: string }

type EventRow = {
  id: number
  name: string
  url: string
  moment: string
  category: EventCategory | null
  signupUrl: string | null
  // Rien quand la fiche n'est pas sur le site.
  publicPath: string | null
  attendees: number | null
  salesCents: number | null
}

export default function Index({ events, states, urls }: { events: EventRow[]; states: Segment[]; urls: { new: string; categories: string } }) {
  return (
    <RecordList
      title="Événements"
      phrase="Fêtes, stages, projections : ce qui se prépare et ce que le site annonce."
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
        { key: 'site', label: 'Site', mobile: 'bare', render: ({ publicPath }) => <Status kind={publicPath ? 'ok' : 'off'} label={publicPath ? 'Publié' : 'Brouillon'} /> },
        { key: 'attendees', label: 'Participants', align: 'right', render: ({ attendees }) => attendees },
        { key: 'sales', label: 'Ventes', align: 'right', mobile: 'aside', render: ({ salesCents }) => salesCents !== null && <Money cents={salesCents} /> },
      ]}
    />
  )
}
