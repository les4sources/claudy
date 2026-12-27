import { Badge, Button, Facts, OPEN_STAY } from '../../ui'
import { useSheet } from './context'
import { Part, Prose, SheetFrame } from './parts'
import type { VenueGroup, VenueProps } from './types'

// Qui est dans ce gîte ou cette salle, au jour choisi sur la carte. En lecture :
// tout se modifie sur la fiche du séjour.
export function VenueSheet({ sheet }: { sheet: VenueProps }) {
  const { view } = useSheet()
  const several = sheet.venues.length > 1
  return (
    <SheetFrame over={sheet.day} title={sheet.title}>
      {sheet.venues.map((venue) => (
        <section key={venue.name} className="ui-ms-venue">
          {several && <h3>{venue.name}</h3>}
          {venue.groups.map((group) => (
            <Group key={group.url} group={group} />
          ))}
          {venue.free && (
            <div className="ui-ms-free">
              <Badge tone="green">Libre</Badge>
              <Facts items={[{ label: venue.free.label, value: venue.free.name ? `${venue.free.name}\n${venue.free.dates}` : 'Aucun à venir' }]} />
            </div>
          )}
        </section>
      ))}
      {sheet.canEdit && (
        <div>
          <Button small variant="ghost" icon="pencil" onClick={() => view.act((map) => map.openPanel(sheet.editUrl))}>
            Modifier le tracé et la liaison
          </Button>
        </div>
      )}
    </SheetFrame>
  )
}

function Group({ group }: { group: VenueGroup }) {
  return (
    <article className="ui-ms-group">
      {(group.departing || group.arriving) && (
        <p className="ui-ms-turn">
          {group.departing && <Badge tone="yellow">Départ</Badge>}
          {group.arriving && <Badge tone="teal">Arrivée</Badge>}
        </p>
      )}
      <h4>{group.name}</h4>
      <Facts
        items={[
          ...group.facts,
          ...(group.event ? [{ label: 'Événement', value: <a href={group.event.url}>{group.event.name}</a> }] : []),
          ...group.lists.map((list) => ({ label: list.title, value: list.items.join('\n') })),
        ]}
      />
      {group.notes.length > 0 && (
        <Part title="Notes internes">
          {group.notes.map((note, index) => (
            <Prose key={index} text={note} />
          ))}
        </Part>
      )}
      <div>
        <Button small href={group.url} {...(group.stay && OPEN_STAY)}>
          {group.stay ? 'Ouvrir le séjour' : 'Ouvrir la réservation'}
        </Button>
      </div>
    </article>
  )
}
