// Modifier UNE ligne de cuisine : un service, une date. Le séjour ne se change
// pas après coup (déplacer une demande, c'est en créer une), et la grille
// appartient à la saisie : corriger une ligne n'en crée jamais d'autres.
// Rendu par `Kitchen::OrdersController#edit`.
import { Head, Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { problems, toParams, type Prestation } from '../../../components/kitchen/prestation'
import { PrestationFields } from '../../../components/kitchen/PrestationFields'
import type { HistoryEntry, OrderFormData } from '../../../components/kitchen/types'
import {
  ActionButton,
  Button,
  Card,
  ChoiceField,
  Facts,
  FormActions,
  FormErrors,
  FormSection,
  Money,
  PageHeader,
  TextField,
  UnsavedGuard,
} from '../../../components/ui'
import { centsToInput } from '../../../utils/money'

const LABELS = { base: 'La demande', kind: 'Type', people: 'Convives', unitPrice: 'Prix par personne', date: 'Date', moment: 'Moment', cancellationReason: 'Motif d’annulation' }

export type Props = OrderFormData & { order: NonNullable<OrderFormData['order']> }

export default function Edit({ order, stay, contactLabel, origin, history, options, cook, gouterCents, trioCents, deleteText, urls }: Props) {
  const form = useForm({
    contactLabel,
    origin,
    cancellationReason: order.cancellationReason,
    prestation: {
      key: 0,
      cells: [],
      kind: order.kind,
      moment: order.moment,
      date: order.date,
      people: order.people,
      unitPrice: centsToInput(order.unitPriceCents),
      responsibleHumanId: order.responsibleHumanId,
      notes: order.notes,
      status: order.status,
    } as Prestation,
  })
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const cancelled = data.prestation.status === 'cancelled'

  const submit = (event: FormEvent) => {
    event.preventDefault()
    const found = problems(data.prestation)
    if (cancelled && !data.cancellationReason.trim()) found.cancellationReason = 'Dis pourquoi la demande est annulée.'
    form.clearErrors()
    if (Object.keys(found).length > 0) return form.setError(found as never)
    form.transform((values) => ({
      meal_order: {
        ...toParams(values.prestation),
        origin: values.origin,
        cancellation_reason: values.cancellationReason,
        ...(stay ? {} : { contact_label: values.contactLabel }),
      },
    }))
    form.patch(urls.submit, { preserveScroll: true })
  }

  return (
    <>
      <Head title="Modifier la demande" />
      <PageHeader
        crumbs={[{ label: 'Cuisine', href: urls.board }, { label: 'Modifier la demande' }]}
        title="Modifier la demande"
        phrase="Changer le type, la date, le moment ou les convives demande un nouvel accord de la cuisine."
        actions={
          <ActionButton
            href={urls.submit}
            method="delete"
            variant="danger"
            icon="trash"
            confirm={{ title: 'Supprimer la demande ?', text: deleteText, confirmLabel: 'Supprimer', danger: true }}
          >
            Supprimer
          </ActionButton>
        }
      />
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <div className="ui-stack">
        <form className="ui-form" onSubmit={submit} noValidate>
          <FormErrors errors={errors} labels={LABELS} />
          <FormSection title="Pour qui">
            {stay ? (
              <Facts items={[{ label: 'Séjour', value: <a href={stay.url}>{stay.label}</a> }]} />
            ) : (
              <TextField
                label="Pour qui ?"
                placeholder="Nom du groupe, de la personne, de l’école…"
                autoComplete="off"
                value={data.contactLabel}
                error={errors.contactLabel}
                hint="Pas encore de séjour. Rattache-la depuis la page Cuisine quand la réservation existera."
                onChange={(event) => form.setData('contactLabel', event.target.value)}
              />
            )}
            <ChoiceField label="D’où vient la demande" options={options.origins} value={data.origin} onChange={(value) => form.setData('origin', value)} />
          </FormSection>
          <FormSection title="Prestation">
            <PrestationFields
              value={data.prestation}
              days={[]}
              rates={{ kinds: options.kinds, gouterCents, trioCents }}
              options={options}
              error={(field) => errors[field]}
              onChange={(patch) => {
                form.setData('prestation', { ...data.prestation, ...patch })
                form.clearErrors(...(Object.keys(patch) as never[]))
              }}
            />
            {cancelled && (
              <TextField
                label="Motif d’annulation"
                value={data.cancellationReason}
                error={errors.cancellationReason}
                hint="La cuisine le reçoit, pas le client."
                onChange={(event) => form.setData('cancellationReason', event.target.value)}
              />
            )}
          </FormSection>
          <FormActions>
            <Button type="submit" variant="primary" loading={form.processing}>
              Enregistrer
            </Button>
            <Link className="ui-btn ui-btn-g" href={urls.board}>
              Annuler
            </Link>
          </FormActions>
        </form>
        {cook && (
          <Card title="Ce qu’on doit à la cuisine">
            <Facts
              items={[
                { label: cook.person, value: <Money cents={cook.feeCents} strong /> },
                { label: 'Calcul', value: cook.how },
                { label: 'Paiement', value: cook.statementUrl ? <a href={cook.statementUrl}>{cook.state}</a> : cook.state },
              ]}
            />
          </Card>
        )}
        <Card title="Historique">
          <History entries={history} />
        </Card>
      </div>
    </>
  )
}

function History({ entries }: { entries: HistoryEntry[] }) {
  if (entries.length === 0) return <p className="ui-hint">Aucun changement enregistré.</p>
  return (
    <ol className="ui-kt-hist">
      {entries.map((entry, index) => (
        <li key={index}>
          <small>
            {entry.at} · {entry.author}
          </small>
          {entry.created && 'Demande créée.'}
          {entry.changes.map((change) => (
            <div key={change.label}>
              <b>{change.label} :</b> {change.before} → {change.after}
            </div>
          ))}
        </li>
      ))}
    </ol>
  )
}
