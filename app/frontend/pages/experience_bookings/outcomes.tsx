// « À confirmer » : les activités validées et passées, dont il faut dire si
// elles ont eu lieu. L'admin global peut trancher plusieurs lignes d'un geste.
// Rendu par `ExperienceBookingsController#outcomes` (`ExperienceBookings::OutcomesProps`).
import { Head } from '@inertiajs/react'
import { useState } from 'react'

import { ActionButton, Button, Card, Dialog, Empty, Notice, PageHeader, PeoplePicker, Row, Rows, type AvatarPerson } from '../../components/ui'
import { sendVisit } from '../../utils/visits'

type Booking = {
  id: number
  name: string
  date: string | null
  time: string
  participants: number
  client: string | null
  // Portée à plusieurs sans personne désignée : ses porteurs, pour dire qui.
  carriers: (AvatarPerson & { id: number })[] | null
  url: string
}

export type Props = { bookings: Booking[]; bulkUrl: string | null; boardUrl: string }

export default function Outcomes({ bookings, bulkUrl, boardUrl }: Props) {
  const [picked, setPicked] = useState<number[]>([])
  // Une ligne tranchée quitte la liste, et la sélection avec elle.
  const chosen = picked.filter((id) => bookings.some((booking) => booking.id === id))
  const toggle = (id: number) => setPicked(chosen.includes(id) ? chosen.filter((other) => other !== id) : [...chosen, id])
  const all = chosen.length === bookings.length
  const sum = `${chosen.length} activité${chosen.length > 1 ? 's' : ''}`

  return (
    <>
      <Head title="À confirmer" />
      <PageHeader
        crumbs={[{ label: 'Activités réservées', href: boardUrl }, { label: 'À confirmer' }]}
        title="À confirmer"
        phrase="Ces activités sont passées : ont-elles eu lieu ?"
        waiting={bookings.length > 0 ? [`${bookings.length} réponse${bookings.length > 1 ? 's' : ''}`] : []}
      />
      {bookings.length === 0 ? (
        <Empty title="Rien à confirmer">Tout est à jour.</Empty>
      ) : (
        <div className="ui-stack">
          <Notice title="Confirmée ne veut pas dire tenue.">Seules celles qui ont eu lieu entrent dans le relevé de rémunération.</Notice>
          <Card title="Activités passées" badge={bookings.length}>
            {bulkUrl && (
              <div className="ui-xo-bulk">
                <Button small onClick={() => setPicked(all ? [] : bookings.map((booking) => booking.id))}>
                  {all ? 'Tout décocher' : 'Tout cocher'}
                </Button>
                {chosen.length > 0 && (
                  <>
                    <span aria-live="polite">{sum}</span>
                    <ActionButton
                      small
                      variant="primary"
                      href={bulkUrl}
                      data={{ experience_booking_ids: chosen, outcome: 'held' }}
                      confirm={{ title: `${sum} : a eu lieu ?`, text: 'Chaque porteur sera payé pour la sienne.', confirmLabel: 'Oui, ça a eu lieu' }}
                    >
                      Ont eu lieu
                    </ActionButton>
                    <ActionButton
                      small
                      href={bulkUrl}
                      data={{ experience_booking_ids: chosen, outcome: 'no_show' }}
                      confirm={{ title: `${sum} : n’a pas eu lieu ?`, text: 'Aucune ne sera payée.', confirmLabel: 'Non, pas eu lieu', danger: true }}
                    >
                      N’ont pas eu lieu
                    </ActionButton>
                  </>
                )}
              </div>
            )}
            <Rows>
              {bookings.map((booking) => (
                <Row
                  key={booking.id}
                  lead={
                    bulkUrl && (
                      <label className="ui-xo-pick">
                        <input type="checkbox" checked={chosen.includes(booking.id)} onChange={() => toggle(booking.id)} aria-label={`Choisir ${booking.name}, ${booking.client ?? booking.date}`} />
                      </label>
                    )
                  }
                  title={booking.name}
                  sub={[
                    [booking.date && `${booking.date} à ${booking.time}`, `${booking.participants} participant${booking.participants > 1 ? 's' : ''}`, booking.client].filter(Boolean).join(' · '),
                    booking.carriers && `Portée par ${booking.carriers.map((carrier) => carrier.name).join(', ')} : dis qui l’a animée`,
                  ]}
                  aside={<Verdict booking={booking} />}
                />
              ))}
            </Rows>
          </Card>
        </div>
      )}
    </>
  )
}

function Verdict({ booking }: { booking: Booking }) {
  const [asking, setAsking] = useState(false)
  const [who, setWho] = useState<number[]>([])
  const [busy, setBusy] = useState(false)
  const held = async () => {
    setBusy(true)
    await sendVisit('patch', booking.url, { outcome: 'held', performed_by_id: who[0] }).then(() => setAsking(false), () => undefined)
    setBusy(false)
  }
  return (
    <div className="ui-row-act">
      {booking.carriers ? (
        <Button small variant="primary" onClick={() => setAsking(true)}>
          A eu lieu
        </Button>
      ) : (
        <ActionButton small variant="primary" method="patch" href={booking.url} data={{ outcome: 'held' }}>
          A eu lieu
        </ActionButton>
      )}
      <ActionButton small method="patch" href={booking.url} data={{ outcome: 'no_show' }}>
        N’a pas eu lieu
      </ActionButton>
      {booking.carriers && (
        <Dialog
          open={asking}
          onClose={() => setAsking(false)}
          over={booking.name}
          title="Qui l’a animée ?"
          footer={
            <>
              <Button variant="primary" disabled={who.length === 0} loading={busy} onClick={held}>
                Enregistrer
              </Button>
              <Button onClick={() => setAsking(false)}>Annuler</Button>
            </>
          }
        >
          <PeoplePicker label="Personne" people={booking.carriers} selected={who} onChange={setWho} />
          <p className="ui-hint">C’est cette personne qui sera rémunérée.</p>
        </Dialog>
      )}
    </div>
  )
}
