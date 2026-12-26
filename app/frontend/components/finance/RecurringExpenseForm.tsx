import { Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { centsToInput, isUnreadable, toCents } from '../../utils/money'
import {
  Button,
  CheckboxField,
  ChoiceField,
  DateField,
  FormActions,
  FormErrors,
  FormSection,
  MoneyField,
  SearchableSelect,
  TextArea,
  TextField,
  UnsavedGuard,
  type SelectOption,
} from '../ui'

export type RecurringExpenseFormProps = {
  expense: {
    label: string
    legalEntityId: string
    thirdPartyId: string
    generalAccountId: string
    frequency: string
    firstDueOn: string
    endsOn: string
    notes: string
    amountCents: number | null
    active: boolean
  }
  entities: SelectOption[]
  suppliers: SelectOption[]
  accounts: SelectOption[]
  frequencies: SelectOption[]
  urls: { index: string; update: string | null }
}

const LABELS = {
  label: 'Libellé',
  amountCents: 'Montant estimé',
  legalEntity: 'Structure',
  frequency: 'Fréquence',
  firstDueOn: 'Première échéance',
  endsOn: 'Fin',
  base: 'La charge',
}

// Ce que la maison paie à date fixe, écrit une fois : une prévision pour la
// trésorerie, jamais une écriture.
export function RecurringExpenseForm({ expense, entities, suppliers, accounts, frequencies, urls }: RecurringExpenseFormProps) {
  const { amountCents, ...fields } = expense
  const form = useForm({ ...fields, amount: centsToInput(amountCents) })
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const set = (change: Partial<typeof data>) => form.setData((before) => ({ ...before, ...change }))

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (isUnreadable(data.amount)) return
    form.transform((all) => ({
      recurring_expense: {
        label: all.label,
        legal_entity_id: all.legalEntityId,
        third_party_id: all.thirdPartyId,
        general_account_id: all.generalAccountId,
        frequency: all.frequency,
        first_due_on: all.firstDueOn,
        ends_on: all.endsOn,
        notes: all.notes,
        amount: centsToInput(toCents(all.amount)),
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
        <FormSection title="La charge">
          <TextField
            label={LABELS.label}
            required
            value={data.label}
            error={errors.label}
            placeholder="Abonnement internet Voo"
            onChange={(event) => set({ label: event.target.value })}
          />
          <MoneyField
            label={LABELS.amountCents}
            required
            value={data.amount}
            error={errors.amountCents}
            placeholder="67,76"
            onChange={(event) => set({ amount: event.target.value })}
          />
          <ChoiceField
            label={LABELS.legalEntity}
            options={entities}
            value={data.legalEntityId}
            error={errors.legalEntity}
            onChange={(legalEntityId) => set({ legalEntityId })}
          />
          <SearchableSelect
            label="Fournisseur"
            clearable
            options={suppliers}
            value={data.thirdPartyId}
            placeholder="Chercher un fournisseur…"
            hint="Avec un fournisseur, sa vraie facture remplace l’estimation dès qu’elle est encodée."
            onChange={(thirdPartyId) => set({ thirdPartyId })}
          />
        </FormSection>
        <FormSection title="La récurrence" hint="Les échéances suivantes se déduisent de la première : un prélèvement du 27 revient le 27.">
          <ChoiceField label={LABELS.frequency} options={frequencies} value={data.frequency} error={errors.frequency} onChange={(frequency) => set({ frequency })} />
          <div className="ui-form-row">
            <DateField
              label={LABELS.firstDueOn}
              required
              value={data.firstDueOn}
              error={errors.firstDueOn}
              onChange={(event) => set({ firstDueOn: event.target.value })}
            />
            <DateField label={LABELS.endsOn} value={data.endsOn} error={errors.endsOn} onChange={(event) => set({ endsOn: event.target.value })} />
          </div>
          <CheckboxField
            label="Charge active"
            hint="Une charge inactive ne compte plus dans la trésorerie."
            checked={data.active}
            onChange={(event) => set({ active: event.target.checked })}
          />
        </FormSection>
        <FormSection title="Pour la suite">
          <SearchableSelect
            label="Compte de charge"
            clearable
            options={accounts}
            value={data.generalAccountId}
            placeholder="Chercher un compte…"
            onChange={(generalAccountId) => set({ generalAccountId })}
          />
          <TextArea
            label="Notes"
            rows={2}
            value={data.notes}
            placeholder="Contrat, n° client, date de renouvellement…"
            onChange={(event) => set({ notes: event.target.value })}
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
