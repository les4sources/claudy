// Les activités réservées : une carte par activité, l'à venir et le passé dans
// deux onglets. Rendu par `ExperienceBookingsController#index`
// (`ExperienceBookings::BoardProps`).
import { Head } from '@inertiajs/react'

import { ActionButton, AvatarStack, Button, Card, Empty, PageHeader, Row, Rows, Segmented, Status, type AvatarPerson, type Segment, type StatusKind } from '../../components/ui'

type Booking = {
  id: number
  date: string
  time: string
  client: string
  url: string
  participants: number
  performer: string | null
  toName: boolean
  refusalReason: string | null
  status: { kind: StatusKind; label: string }
  confirmUrl: string | null
  refusalUrl: string | null
}

export type Props = {
  past: boolean
  views: Segment[]
  pendingCount: number
  awaitingOutcomeCount: number
  outcomesUrl: string
  groups: { id: number; name: string; carriers: AvatarPerson[]; bookings: Booking[] }[]
}

export default function Index({ past, views, pendingCount, awaitingOutcomeCount, outcomesUrl, groups }: Props) {
  const waiting = [
    pendingCount > 0 && `${pendingCount} à valider`,
    awaitingOutcomeCount > 0 && `${awaitingOutcomeCount} dont il faut dire si elle${awaitingOutcomeCount > 1 ? 's ont' : ' a'} eu lieu`,
  ].filter((item): item is string => Boolean(item))
  return (
    <>
      <Head title="Activités réservées" />
      <PageHeader
        title="Activités réservées"
        waiting={waiting}
        actions={
          awaitingOutcomeCount > 0 && (
            <Button icon="check" href={outcomesUrl}>
              Dire si elles ont eu lieu ({awaitingOutcomeCount})
            </Button>
          )
        }
      />
      <Segmented label="Quelles activités" items={views} />
      <div className="ui-stack ui-xb">
        {groups.length === 0 && <Empty>{past ? 'Aucune activité passée.' : 'Aucune activité à venir pour l’instant.'}</Empty>}
        {groups.map((group) => (
          <Card
            key={group.id}
            title={group.name}
            sub={
              group.carriers.length > 0 && (
                <span className="ui-xb-by">
                  <AvatarStack people={group.carriers.slice(0, 3)} small />
                  <span aria-hidden="true">{group.carriers.map((carrier) => carrier.name).join(', ')}</span>
                </span>
              )
            }
          >
            <Rows>
              {group.bookings.map((booking) => (
                <BookingRow key={booking.id} booking={booking} />
              ))}
            </Rows>
          </Card>
        ))}
      </div>
    </>
  )
}

function BookingRow({ booking }: { booking: Booking }) {
  const facts = [
    `${booking.participants} participant${booking.participants > 1 ? 's' : ''}`,
    booking.performer && `tenue par ${booking.performer}`,
    booking.toName && 'à désigner : qui l’anime',
  ]
  return (
    <Row
      time={{ at: booking.date, note: booking.time }}
      title={booking.client}
      href={booking.url}
      sub={[facts.filter(Boolean).join(' · '), booking.refusalReason && `Raison du refus : ${booking.refusalReason}`]}
      status={<Status {...booking.status} />}
      aside={
        booking.confirmUrl &&
        booking.refusalUrl && (
          <div className="ui-row-act">
            <ActionButton small variant="primary" method="patch" href={booking.confirmUrl}>
              Valider
            </ActionButton>
            <Button small href={booking.refusalUrl}>
              Refuser
            </Button>
          </div>
        )
      }
    />
  )
}
