// La fiche d'une réservation d'activité : l'adresse des notifications et de son
// fil de commentaires. Les gestes (valider, refuser, dire si elle a eu lieu)
// restent dans la liste et « À confirmer ». Rendu par
// `ExperienceBookingsController#show` (`ExperienceBookings::ShowProps`).
import { Head, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { CommentThread, type ThreadProps } from '../../components/comments/CommentThread'
import { Button, Card, Facts, FormActions, Money, MoneyField, OPEN_STAY, PageHeader, SearchableSelect, Status, StayModal, TextField, UnsavedGuard, type Fact, type SelectOption, type StatusKind } from '../../components/ui'
import { centsToInput, isUnreadable, UNREADABLE_AMOUNT } from '../../utils/money'

type Payout = { url: string; performedById: string; people: SelectOption[]; defaultPerformer: string | null }

export type Props = {
  name: string
  date: string
  time: string | null
  participants: number
  duration: string | null
  standardDuration: string | null
  stay: { label: string; url: string }
  carriers: string | null
  shared: boolean
  performer: string | null
  performerMissing: boolean
  feeCents: number | null
  statement: string | null
  status: { kind: StatusKind; label: string }
  refusalReason: string | null
  payout: Payout | null
  thread: ThreadProps
  boardUrl: string
}

export default function Show(props: Props) {
  const { name, date, time, participants, duration, standardDuration, stay, carriers, shared, performer, performerMissing, feeCents, statement, status, refusalReason, payout, thread, boardUrl } = props
  const facts: (Fact | false)[] = [
    { label: 'Créneau', value: [date, time].filter(Boolean).join(' à ') },
    { label: 'Séjour', value: <a href={stay.url} {...OPEN_STAY}>{stay.label}</a> },
    { label: 'Participants', value: participants },
    duration !== null && { label: 'Durée', value: standardDuration ? `${duration} (durée standard ${standardDuration})` : duration },
    carriers !== null && { label: shared ? 'Porteur·euses' : 'Porteur·euse', value: carriers },
    (performer !== null || performerMissing) && { label: 'Tenue par', value: performer ?? <span className="ui-warn-t">À désigner</span> },
    feeCents !== null && { label: 'Rémunération', value: <><Money cents={feeCents} />{statement && ` sur le relevé ${statement}`}</> },
    refusalReason !== null && { label: 'Raison du refus', value: refusalReason },
  ]
  return (
    <StayModal>
      <Head title={name} />
      <PageHeader crumbs={[{ label: 'Activités réservées', href: boardUrl }, { label: name }]} title={name} tags={<Status {...status} />} />
      <div className="ui-stack ui-xb-sheet">
        <Card title="Réservation">
          <Facts items={facts.filter((fact): fact is Fact => fact !== false)} />
        </Card>
        {payout && <PayoutForm key={`${payout.performedById}-${duration}-${feeCents}`} payout={payout} duration={duration} feeCents={feeCents} shared={shared} />}
        <CommentThread thread={thread} title="Commentaires" />
      </div>
    </StayModal>
  )
}

// Qui a tenu la prestation, et combien on lui doit.
function PayoutForm({ payout, duration, feeCents, shared }: { payout: Payout; duration: string | null; feeCents: number | null; shared: boolean }) {
  const form = useForm({ performedById: payout.performedById, duration: duration ?? '', fee: centsToInput(feeCents) })
  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (isUnreadable(form.data.fee)) return form.setError('fee', UNREADABLE_AMOUNT)
    form.clearErrors()
    form.transform((data) => ({ experience_booking: { performed_by_id: data.performedById, effective_duration: data.duration, carrier_fee: data.fee } }))
    form.patch(payout.url, { preserveScroll: true, preserveState: true })
  }
  return (
    <Card title="Rémunération">
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form onSubmit={submit} noValidate>
        <div className="ui-xp-f3">
          <SearchableSelect
            label="Tenue par"
            options={payout.people}
            value={form.data.performedById}
            clearable
            placeholder={payout.defaultPerformer ?? 'À désigner'}
            onChange={(value) => form.setData('performedById', value)}
          />
          <TextField label="Durée prestée" placeholder="1h30, 1,5 ou 90 min" autoComplete="off" value={form.data.duration} onChange={(event) => form.setData('duration', event.target.value)} />
          <MoneyField label="Rémunération" placeholder="calculée à la validation" value={form.data.fee} error={form.errors.fee} onChange={(event) => form.setData('fee', event.target.value)} />
        </div>
        <p className="ui-hint">
          {shared ? 'La personne qui a animé l’activité est payée' : 'Sans autre nom, le porteur de l’activité est payé'} au tarif horaire × la durée prestée.
        </p>
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            Enregistrer
          </Button>
        </FormActions>
      </form>
    </Card>
  )
}
