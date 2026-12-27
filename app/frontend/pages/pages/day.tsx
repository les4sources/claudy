// La fiche d'un JOUR : les rôles, la note pour la veille, ce qui est encore
// libre, et qui occupe chaque chambre et chaque espace. Aucun montant.
// Rendu par `PagesController#day` (`Days::PageProps`).
import { Head, Link } from '@inertiajs/react'

import { Places, type Place } from '../../components/days/Places'
import { Roles, type DayRole } from '../../components/days/Roles'
import { WatchNote, type Note } from '../../components/days/WatchNote'
import { Button, Card, Icon, PageHeader, Status, StayModal } from '../../components/ui'

export type Props = {
  date: string
  title: string
  today: boolean
  editable: boolean
  roles: DayRole[]
  note: Note
  lodgings: { id: number; name: string; free: boolean }[]
  floors: { label: string; rooms: Place[] }[]
  spaces: Place[]
  urls: { previous: string; next: string; today: string; agenda: string; roles: string }
}

export default function Day({ date, title, today, editable, roles, note, lodgings, floors, spaces, urls }: Props) {
  const rooms = floors.flatMap((floor) => floor.rooms)
  const count = (places: Place[]) => places.filter((place) => place.taken.length > 0).length
  return (
    <StayModal>
      <Head title={title} />
      <PageHeader
        over={today ? 'Aujourd’hui' : undefined}
        title={title}
        phrase={`${count(rooms)} chambre${count(rooms) > 1 ? 's' : ''} sur ${rooms.length} et ${count(spaces)} espace${count(spaces) > 1 ? 's' : ''} sur ${spaces.length} occupés.`}
        actions={
          <>
            <nav className="ui-dy-nav" aria-label="Changer de jour">
              <Link className="ui-ibtn ui-ibtn-o" href={urls.previous} aria-label="Jour précédent" title="Jour précédent">
                <Icon name="left" />
              </Link>
              {!today && (
                <Link className="ui-btn" href={urls.today}>
                  Aujourd’hui
                </Link>
              )}
              <Link className="ui-ibtn ui-ibtn-o" href={urls.next} aria-label="Jour suivant" title="Jour suivant">
                <Icon name="right" />
              </Link>
            </nav>
            <Button href={urls.agenda} icon="calendar">
              Agenda
            </Button>
          </>
        }
      />
      <div className="ui-split">
        <div className="ui-stack">
          <Card title="Chambres" badge={`${count(rooms)} sur ${rooms.length}`}>
            {floors.map((floor) => (
              <section className="ui-dy-floor" key={floor.label}>
                <h3 className="ui-label">{floor.label}</h3>
                <Places places={floor.rooms} />
              </section>
            ))}
          </Card>
          <Card title="Espaces" badge={`${count(spaces)} sur ${spaces.length}`}>
            <Places places={spaces} />
          </Card>
        </div>
        <div className="ui-stack">
          <Roles roles={roles} date={date} editable={editable} url={urls.roles} />
          <WatchNote key={date} note={note} date={date} editable={editable} />
          <Card title="Gîtes">
            <ul className="ui-dy-lodgings">
              {lodgings.map((lodging) => (
                <li key={lodging.id}>
                  {lodging.name}
                  <Status kind={lodging.free ? 'ok' : 'off'} label={lodging.free ? 'Libre' : 'Pas disponible'} />
                </li>
              ))}
            </ul>
          </Card>
        </div>
      </div>
    </StayModal>
  )
}
