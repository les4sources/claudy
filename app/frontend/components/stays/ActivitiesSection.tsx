// ACTIVITÉS : les souhaits à placer (Malau appelle le porteur, puis place d'un
// clic), les activités réservées, celles qu'on a retirées, et l'ajout.
import { useState } from 'react'

import { shortName } from '../../utils/short_name'
import { Avatar, ChoiceField, DateField, Icon, SearchableSelect, Status, TextField } from '../ui'
import { Act, ActForm, Item, Items, Reveal, Section } from './parts'
import { ACTIVITY_STATUSES, type Activities, type ActivityBooking, type ActivityStatus, type Person, type Wish } from './types'

export function ActivitiesSection({ activities }: { activities: Activities }) {
  return (
    <Section
      title="Activités"
      meta={
        activities.toConfirm > 0 && (
          <a className="ui-card-link" href={activities.outcomesUrl}>
            {`A-t-elle eu lieu ? (${activities.toConfirm})`}
          </a>
        )
      }
    >
      {activities.wishes.length > 0 && (
        <div className="ui-sd-wishes">
          <h4>{`Souhaits à placer (${activities.wishes.length})`}</h4>
          <Items>
            {activities.wishes.map((wish) => (
              <WishItem key={wish.id} wish={wish} />
            ))}
          </Items>
          <p className="ui-hint">{activities.wishNote}</p>
        </div>
      )}
      {activities.bookings.length > 0 ? (
        <ul className="ui-sd-payments">
          {activities.bookings.map((booking) => (
            <BookingLine key={booking.id} booking={booking} />
          ))}
        </ul>
      ) : (
        <p className="ui-empty">Aucune activité sur ce séjour.</p>
      )}
      {activities.removed.length > 0 && (
        <ul className="ui-sd-removed" aria-label="Activités retirées">
          {activities.removed.map((booking) => (
            <li key={booking.id}>
              <span>
                <s>{booking.name}</s>
                {booking.date && ` · ${booking.date}`}
              </span>
              <Act url={booking.restoreUrl} variant="ghost" title="Remettre cette activité sur le séjour (personne n’est prévenu)">
                Rétablir
              </Act>
            </li>
          ))}
        </ul>
      )}
      <Reveal label="Ajouter une activité">{(close) => <NewBooking activities={activities} onDone={close} />}</Reveal>
      <Reveal label="Noter un souhait">{(close) => <NewWish activities={activities} onDone={close} />}</Reveal>
    </Section>
  )
}

function PerformerSelect({ people, value, onChange, required = false }: { people: Person[]; value: string; onChange: (value: string) => void; required?: boolean }) {
  return (
    <SearchableSelect
      label="Qui l’anime"
      placeholder="Choisir une personne…"
      options={people.map((person) => ({ value: person.id, label: shortName(person, people) }))}
      value={value}
      onChange={onChange}
      required={required}
      clearable={!required}
    />
  )
}

function WishItem({ wish }: { wish: Wish }) {
  const [date, setDate] = useState(wish.date ?? '')
  const [startsAt, setStartsAt] = useState(wish.startsAt ?? '')
  const [participants, setParticipants] = useState(String(wish.participants ?? ''))
  const [performer, setPerformer] = useState('')
  return (
    <Item
      icon="compass"
      title={wish.name}
      detail={[wish.carriers && `à voir avec ${wish.carriers}`, wish.notes].filter(Boolean).join(' · ')}
      amount={wish.price}
    >
      <ActForm
        url={wish.placeUrl}
        className="ui-pay-form is-tight"
        data={() => ({ stay_activity_wish: { wished_on: date, starts_at: startsAt, participants }, performed_by_id: performer })}
        submit="Placer"
        extra={
          <Act
            url={wish.url}
            method="delete"
            variant="ghost"
            confirm={{ title: `Retirer le souhait « ${wish.name} » ?`, confirmLabel: 'Retirer le souhait', danger: true }}
          >
            Retirer
          </Act>
        }
      >
        <DateField label="Jour" required value={date} onChange={(event) => setDate(event.target.value)} />
        <TextField label="Heure" required placeholder="10h" value={startsAt} onChange={(event) => setStartsAt(event.target.value)} />
        <TextField label="Personnes" type="number" min={1} required value={participants} onChange={(event) => setParticipants(event.target.value)} />
        {wish.performers && <PerformerSelect people={wish.performers} value={performer} onChange={setPerformer} />}
      </ActForm>
    </Item>
  )
}

function BookingLine({ booking }: { booking: ActivityBooking }) {
  const [open, setOpen] = useState(false)
  return (
    <li className="ui-pay">
      <details open={open} onToggle={(event) => setOpen(event.currentTarget.open)}>
        <summary className="ui-pay-row is-top">
          {booking.carrier ? (
            <span title={booking.carrier.name}>
              <Avatar person={booking.carrier} small />
            </span>
          ) : (
            <span className="ui-sd-item-i" title="Sans porteur">
              <Icon name="compass" size={20} />
            </span>
          )}
          <span className="ui-pay-m">
            <b>{booking.name}</b>
            <span className="ui-pay-s">{`${booking.when} · ${booking.participants} personne${booking.participants > 1 ? 's' : ''}`}</span>
            {booking.adjusted && (
              <span className="ui-pay-s">
                {booking.adjusted}
                {booking.standard && ` · durée standard ${booking.standard}`}
              </span>
            )}
            {booking.missing && <span className="ui-pay-s">{booking.missing}</span>}
            <span className="ui-pay-s">
              <Status {...booking.status} />
            </span>
          </span>
          <span className="ui-pay-c">
            <Icon name="up" size={18} />
          </span>
          <span className="ui-sr">Modifier cette activité</span>
        </summary>
        {open && <EditBooking booking={booking} onDone={() => setOpen(false)} />}
      </details>
      {booking.confirm && (
        <div className="ui-pay-from">
          <Act url={booking.confirm.url} title={booking.confirm.title} icon="check">
            Confirmer
          </Act>
          <span>{booking.confirm.title}</span>
        </div>
      )}
    </li>
  )
}

function EditBooking({ booking, onDone }: { booking: ActivityBooking; onDone: () => void }) {
  const [participants, setParticipants] = useState(String(booking.participants))
  const [duration, setDuration] = useState(booking.duration ?? '')
  const [performer, setPerformer] = useState(booking.performer ?? '')
  const [date, setDate] = useState(booking.slot?.date ?? '')
  const [startsAt, setStartsAt] = useState(booking.slot?.startsAt ?? '')
  return (
    <div className="ui-pay-edit">
      <ActForm
        url={booking.url}
        method="patch"
        className="ui-pay-form"
        data={() => ({
          experience_booking: {
            participants,
            ...(booking.slot && { available_on: date, starts_at: startsAt }),
            ...(booking.duration !== null && { effective_duration: duration }),
            ...(booking.performers && { performed_by_id: performer }),
          },
        })}
        submit="Enregistrer"
        onDone={onDone}
      >
        {booking.slot && (
          <>
            <DateField label="Jour" required value={date} onChange={(event) => setDate(event.target.value)} />
            <TextField label="Heure" required placeholder="10h" value={startsAt} onChange={(event) => setStartsAt(event.target.value)} />
          </>
        )}
        <TextField label="Participants" type="number" min={1} required value={participants} onChange={(event) => setParticipants(event.target.value)} />
        {booking.duration !== null && (
          <TextField
            label="Durée effective"
            hint={`« 1h30 », « 90 min ». C’est elle qui paie le porteur${booking.standard ? ` (standard : ${booking.standard})` : ''}.`}
            autoComplete="off"
            value={duration}
            onChange={(event) => setDuration(event.target.value)}
          />
        )}
        {booking.performers && (
          <div className="ui-pay-wide">
            <PerformerSelect people={booking.performers} value={performer} onChange={setPerformer} required={booking.performerRequired} />
          </div>
        )}
      </ActForm>
      <div className="ui-pay-more">
        <Act url={booking.url} method="delete" icon="trash" variant="ghost">
          Retirer du séjour
        </Act>
      </div>
    </div>
  )
}

// L'accueil a déjà vu avec le porteur si c'est possible : on note l'activité, le
// jour et l'heure convenus, sans parler de créneau (Michael, 2026-12-30).
function NewBooking({ activities, onDone }: { activities: Activities; onDone: () => void }) {
  const [experience, setExperience] = useState('')
  const [date, setDate] = useState(activities.defaultDate ?? '')
  const [startsAt, setStartsAt] = useState('')
  const [participants, setParticipants] = useState(String(activities.defaultPeople ?? ''))
  const [performer, setPerformer] = useState('')
  const [status, setStatus] = useState<ActivityStatus>('pending')
  const performers = activities.catalogue.find(({ value }) => value === experience)?.performers
  return (
    <ActForm
      url={activities.url}
      data={() => ({ experience_booking: { experience_id: experience, available_on: date, starts_at: startsAt, participants, status, performed_by_id: performers ? performer : '' } })}
      submit="Ajouter l’activité"
      onDone={onDone}
    >
      <div className="ui-pay-wide">
        <SearchableSelect label="Activité" placeholder="Chercher une activité…" options={activities.catalogue} value={experience} onChange={setExperience} required />
      </div>
      <DateField label="Jour" required value={date} onChange={(event) => setDate(event.target.value)} />
      <TextField label="Heure" required placeholder="10h" value={startsAt} onChange={(event) => setStartsAt(event.target.value)} />
      <TextField label="Participants" type="number" min={1} required value={participants} onChange={(event) => setParticipants(event.target.value)} />
      {performers && <PerformerSelect people={performers} value={performer} onChange={setPerformer} />}
      <div className="ui-pay-wide">
        <ChoiceField
          label="État"
          options={ACTIVITY_STATUSES}
          value={status}
          onChange={(value) => setStatus(value as ActivityStatus)}
          hint={status === 'pending' ? 'Tu la confirmeras d’un clic. Personne n’est prévenu.' : activities.tellsCustomer ? 'Le client est prévenu par email.' : 'Aucun email ne part au client.'}
        />
      </div>
    </ActForm>
  )
}

function NewWish({ activities, onDone }: { activities: Activities; onDone: () => void }) {
  const [experience, setExperience] = useState('')
  const [date, setDate] = useState('')
  const [startsAt, setStartsAt] = useState('')
  const [participants, setParticipants] = useState('')
  const [notes, setNotes] = useState('')
  return (
    <ActForm
      url={activities.wishUrl}
      data={() => ({ stay_activity_wish: { experience_id: experience, wished_on: date, starts_at: startsAt, participants, notes } })}
      submit="Noter le souhait"
      onDone={onDone}
    >
      <div className="ui-pay-wide">
        <SearchableSelect label="Activité" placeholder="Chercher une activité…" options={activities.catalogue} value={experience} onChange={setExperience} required />
      </div>
      <DateField label="Jour" value={date} onChange={(event) => setDate(event.target.value)} />
      <TextField label="Heure" placeholder="10h" value={startsAt} onChange={(event) => setStartsAt(event.target.value)} />
      <TextField label="Personnes" type="number" min={1} value={participants} onChange={(event) => setParticipants(event.target.value)} />
      <TextField label="Note (facultatif)" value={notes} onChange={(event) => setNotes(event.target.value)} />
    </ActForm>
  )
}
