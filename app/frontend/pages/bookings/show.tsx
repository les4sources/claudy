// La fiche d'une réservation d'avant les séjours, hébergement ou espace. On la
// consulte ; tout se modifie, paiements compris, depuis son séjour.
// Rendu par `BookingsController` et `SpaceBookingsController` (`Bookings::SheetProps`).
import { Head } from '@inertiajs/react'

import type { StatusOf } from '../../components/stays/types'
import {
  ActionButton,
  Badge,
  Button,
  Card,
  Empty,
  Facts,
  Money,
  Notice,
  OPEN_STAY,
  PageHeader,
  PLATFORMS,
  RichTextView,
  Row,
  Rows,
  Status,
  StayModal,
  type Fact,
  type Platform,
} from '../../components/ui'

export type Props = {
  kind: 'lodging' | 'space'
  name: string
  dates: string
  status: StatusOf
  deleted: boolean
  platform: Platform | null
  contact: { name: string | null; email: string | null; phone: string | null }
  people: string | null
  place: string | null
  arrival: string | null
  departure: string | null
  options: string[]
  days: { date: string; places: string; url: string }[]
  comments: string | null
  publicNotesHtml: string | null
  notes: string | null
  money: {
    status: StatusOf | null
    invoice: StatusOf | null
    method: string | null
    priceCents: number | null
    paidCents: number | null
    advanceCents?: number | null
    depositCents?: number | null
    tier?: string | null
    duration?: string | null
  }
  payments: { id: number; date: string; method: string; amountCents: number; status: StatusOf | null; url: string }[]
  views: { count: number; days?: number; first?: string; last?: string } | null
  event: { name: string; url: string } | null
  urls: { index: string; stay: string | null; edit: string | null; agenda: string; destroy: string | null; public: string }
}

const cents = (value?: number | null) => (value === null || value === undefined ? null : <Money cents={value} />)

export default function Show(props: Props) {
  const { kind, name, contact, urls } = props
  return (
    <StayModal>
      <Head title={name} />
      <PageHeader
        title={name}
        crumbs={[{ label: kind === 'space' ? 'Anciennes réservations d’espaces' : 'Anciennes réservations d’hébergement', href: urls.index }, { label: name }]}
        tags={
          <>
            <Status {...props.status} />
            {props.platform && <Badge>{PLATFORMS[props.platform]}</Badge>}
          </>
        }
        phrase={props.dates}
        actions={
          <>
            <Button href={urls.agenda} icon="calendar">
              Agenda
            </Button>
            <Button href={urls.public} external icon="external">
              Page client
            </Button>
            {urls.stay && (
              <Button href={urls.stay} {...(OPEN_STAY as object)}>
                Voir le séjour
              </Button>
            )}
            {urls.edit && (
              <Button variant="primary" icon="pencil" href={urls.edit}>
                Modifier le séjour
              </Button>
            )}
          </>
        }
      />
      <div className="ui-split">
        <div className="ui-stack">
          {!urls.stay && !props.deleted && (
            <Notice title="Cette réservation n’a pas de séjour">Elle se consulte encore, mais ne se modifie plus.</Notice>
          )}
          <Card title="La réservation">
            <Facts items={facts(props)} />
          </Card>
          <Card title={kind === 'space' ? 'Espaces, jour par jour' : 'Chambres, nuit par nuit'}>
            {props.days.length === 0 ? (
              <Empty>{kind === 'space' ? 'Aucun espace réservé.' : 'Aucune chambre réservée.'}</Empty>
            ) : (
              <Rows>
                {props.days.map((day) => (
                  <Row key={day.url} icon={kind === 'space' ? 'room' : 'bed'} title={day.date} href={day.url} sub={[day.places]} />
                ))}
              </Rows>
            )}
          </Card>
          {props.comments && (
            <Card title="Commentaire du client">
              <p className="ui-prewrap">{props.comments}</p>
            </Card>
          )}
          {props.publicNotesHtml && (
            <Card title="Note visible par le client">
              <RichTextView html={props.publicNotesHtml} />
            </Card>
          )}
          {props.notes && (
            <Card title="Note interne">
              <p className="ui-prewrap">{props.notes}</p>
            </Card>
          )}
        </div>
        <div className="ui-stack">
          <Card title="Contact">
            <Facts
              items={known([
                { label: 'Nom', value: contact.name },
                { label: 'Email', value: contact.email && <a href={`mailto:${contact.email}`}>{contact.email}</a> },
                { label: 'Téléphone', value: contact.phone && <a href={`tel:${contact.phone}`}>{contact.phone}</a> },
              ])}
            />
          </Card>
          <Card title="Paiement">
            <Facts items={moneyFacts(props)} />
            {props.payments.length > 0 && (
              <div className="ui-rows-sub">
                <Rows>
                  {props.payments.map((payment) => (
                    <Row
                      key={payment.id}
                      icon="receipt"
                      title={payment.date}
                      href={payment.url}
                      sub={[payment.method]}
                      status={payment.status && <Status {...payment.status} />}
                      aside={<Money cents={payment.amountCents} />}
                    />
                  ))}
                </Rows>
              </div>
            )}
            {urls.stay && <p className="ui-muted">Un paiement s’ajoute ou se corrige sur le séjour.</p>}
          </Card>
          {props.views && (
            <Card title="Consultations de la page client">
              {props.views.count === 0 ? (
                <Empty>Le client n’a pas encore ouvert sa page.</Empty>
              ) : (
                <Facts
                  items={[
                    { label: 'Ouvertures', value: `${props.views.count}, sur ${props.views.days} jour${(props.views.days ?? 0) > 1 ? 's' : ''}` },
                    { label: 'Première', value: props.views.first },
                    { label: 'Dernière', value: props.views.last },
                  ]}
                />
              )}
            </Card>
          )}
          {urls.destroy && (
            <div>
              <ActionButton
                href={urls.destroy}
                method="delete"
                variant="ghost"
                icon="trash"
                confirm={{
                  title: 'Supprimer cette réservation ?',
                  text: `${name}, ${props.dates}. Ses dates se libèrent sur l’agenda.`,
                  confirmLabel: 'Supprimer',
                  danger: true,
                }}
              >
                Supprimer la réservation
              </ActionButton>
            </div>
          )}
        </div>
      </div>
    </StayModal>
  )
}

// Ce qui n'est pas renseigné ne prend pas de ligne : ces fiches sont anciennes.
const known = (items: Fact[]) => items.filter((item) => item.value !== null && item.value !== undefined && item.value !== '')

function facts(props: Props): Fact[] {
  return known([
    { label: 'Dates', value: props.dates },
    { label: 'Hébergement', value: props.place },
    { label: 'Personnes', value: props.people },
    { label: 'Arrivée', value: props.arrival },
    { label: 'Départ', value: props.departure },
    { label: 'Durée', value: props.money.duration },
    { label: 'Options', value: props.options.join(', ') },
    { label: 'Événement', value: props.event && <a href={props.event.url}>{props.event.name}</a> },
  ])
}

function moneyFacts({ money }: Props): Fact[] {
  return known([
    { label: 'État', value: money.status && <Status {...money.status} /> },
    { label: 'Prix', value: cents(money.priceCents) ?? 'Pas encore fixé' },
    { label: 'Payé', value: cents(money.paidCents) },
    { label: 'Acompte', value: cents(money.advanceCents) },
    { label: 'Caution', value: cents(money.depositCents) },
    { label: 'Tarif', value: money.tier },
    { label: 'Moyen prévu', value: money.method },
    { label: 'Facture', value: money.invoice && <Status {...money.invoice} /> },
  ])
}
