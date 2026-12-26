import { Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import {
  Button,
  CheckboxField,
  ChoiceField,
  DateField,
  FormActions,
  FormErrors,
  FormSection,
  SearchableSelect,
  TextArea,
  TextField,
  UnsavedGuard,
  type SelectOption,
} from '../ui'

export type ObligationFormProps = {
  obligation: {
    title: string
    legalEntityId: string
    frequency: string
    firstDueOn: string
    endsOn: string
    covers: string
    responsibleUserId: string
    instructions: string
    payment: boolean
    active: boolean
  }
  entities: SelectOption[]
  frequencies: SelectOption[]
  covers: SelectOption[]
  people: SelectOption[]
  urls: { deadlines: string; index: string; update: string | null }
}

const LABELS = {
  title: 'Intitulé',
  legalEntity: 'Structure',
  frequency: 'Fréquence',
  firstDueOn: 'Première échéance à suivre',
  covers: 'Chaque échéance couvre',
  endsOn: 'Plus d’échéance après le',
  base: 'L’obligation',
}

// Une règle de l'échéancier : écrite une fois, ses échéances se génèrent sur les
// douze prochains mois dès l'enregistrement.
export function ObligationForm({ obligation, entities, frequencies, covers, people, urls }: ObligationFormProps) {
  const form = useForm(obligation)
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const set = (change: Partial<typeof data>) => form.setData((before) => ({ ...before, ...change }))

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform((all) => ({
      compliance_obligation: {
        title: all.title,
        legal_entity_id: all.legalEntityId,
        frequency: all.frequency,
        first_due_on: all.firstDueOn,
        ends_on: all.endsOn,
        covers: all.covers,
        responsible_user_id: all.responsibleUserId,
        instructions: all.instructions,
        payment: all.payment ? '1' : '0',
        active: all.active ? '1' : '0',
      },
    }))
    if (urls.update) form.patch(urls.update, { preserveScroll: true })
    else form.post(urls.index, { preserveScroll: true })
  }

  return (
    <>
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <FormSection title="L’obligation">
          <TextField
            label={LABELS.title}
            required
            value={data.title}
            error={errors.title}
            hint="Sans la période : « Déclaration TVA », pas « TVA TR3 26 ». La période s’ajoute d’elle-même à chaque échéance."
            onChange={(event) => set({ title: event.target.value })}
          />
          <ChoiceField
            label={LABELS.legalEntity}
            options={entities}
            value={data.legalEntityId}
            error={errors.legalEntity}
            onChange={(legalEntityId) => set({ legalEntityId })}
          />
          <CheckboxField
            label="C’est un paiement"
            hint="Précompte immobilier, assurance… L’échéance se soldera par sa facture d’achat, et apparaîtra dans « À payer » tant que la facture n’est pas encodée."
            checked={data.payment}
            onChange={(event) => set({ payment: event.target.checked })}
          />
        </FormSection>
        <FormSection title="Le rythme">
          <ChoiceField label={LABELS.frequency} options={frequencies} value={data.frequency} error={errors.frequency} onChange={(frequency) => set({ frequency })} />
          <ChoiceField label={LABELS.covers} options={covers} value={data.covers} error={errors.covers} onChange={(value) => set({ covers: value })} />
          <div className="ui-form-row">
            <DateField
              label={LABELS.firstDueOn}
              required
              value={data.firstDueOn}
              error={errors.firstDueOn}
              hint="Les suivantes s’en déduisent : même jour, tous les 1, 3 ou 12 mois."
              onChange={(event) => set({ firstDueOn: event.target.value })}
            />
            <DateField label={LABELS.endsOn} value={data.endsOn} error={errors.endsOn} onChange={(event) => set({ endsOn: event.target.value })} />
          </div>
        </FormSection>
        <FormSection title="Qui, et comment">
          <SearchableSelect
            label="Reçoit les rappels"
            clearable
            options={people}
            value={data.responsibleUserId}
            placeholder="Les destinataires comptables des réglages"
            onChange={(responsibleUserId) => set({ responsibleUserId })}
          />
          <TextArea
            label="Mode opératoire"
            rows={4}
            value={data.instructions}
            hint="Où, avec quoi, qui s’en charge. Ex. « Encoder dans Triodos pour la date limite »."
            onChange={(event) => set({ instructions: event.target.value })}
          />
          <CheckboxField
            label="Obligation active"
            hint="Désactivée, elle ne produit plus d’échéance ; les échéances futures auxquelles personne n’a touché sont retirées."
            checked={data.active}
            onChange={(event) => set({ active: event.target.checked })}
          />
        </FormSection>
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            Enregistrer
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.index}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
