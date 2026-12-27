import { Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { centsToInput, isUnreadable, toCents } from '../../utils/money'
import {
  Button,
  CheckboxField,
  ChoiceField,
  FormActions,
  FormErrors,
  FormSection,
  MoneyField,
  SearchableSelect,
  TextField,
  UnsavedGuard,
  type SelectOption,
} from '../ui'

export type AllocationRuleFormProps = {
  rule: {
    label: string
    position: string
    confidence: string
    counterpartyIban: string
    counterpartyNameContains: string
    communicationContains: string
    direction: string
    cashAccountId: string
    generalAccountId: string
    legalEntityId: string
    teamId: string
    eventId: string
    active: boolean
    minAmountCents: number | null
    maxAmountCents: number | null
  }
  directions: SelectOption[]
  cashAccounts: SelectOption[]
  accounts: SelectOption[]
  entities: SelectOption[]
  teams: SelectOption[]
  events: SelectOption[]
  urls: { index: string; rule: string | null }
}

const LABELS = {
  label: 'Libellé',
  position: 'Ordre',
  confidence: 'Confiance (%)',
  direction: 'Sens',
  generalAccount: 'Compte général',
  legalEntity: 'Structure',
  base: 'Les critères',
}

// Une règle : ce qu'une ligne doit avoir pour être reconnue, et l'affectation
// proposée alors. Elle propose ; elle n'affecte jamais.
export function AllocationRuleForm({ rule, directions, cashAccounts, accounts, entities, teams, events, urls }: AllocationRuleFormProps) {
  const { minAmountCents, maxAmountCents, ...fields } = rule
  const form = useForm({ ...fields, minAmount: centsToInput(minAmountCents), maxAmount: centsToInput(maxAmountCents) })
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const set = (change: Partial<typeof data>) => form.setData((before) => ({ ...before, ...change }))

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (isUnreadable(data.minAmount) || isUnreadable(data.maxAmount)) return
    form.transform((all) => ({
      allocation_rule: {
        label: all.label,
        position: all.position,
        confidence: all.confidence,
        active: all.active ? '1' : '0',
        counterparty_iban: all.counterpartyIban,
        counterparty_name_contains: all.counterpartyNameContains,
        communication_contains: all.communicationContains,
        direction: all.direction,
        min_amount: centsToInput(toCents(all.minAmount)),
        max_amount: centsToInput(toCents(all.maxAmount)),
        cash_account_id: all.cashAccountId,
        general_account_id: all.generalAccountId,
        legal_entity_id: all.legalEntityId,
        team_id: all.teamId,
        event_id: all.eventId,
      },
    }))
    if (urls.rule) form.patch(urls.rule, { preserveScroll: true })
    else form.post(urls.index, { preserveScroll: true })
  }

  return (
    <>
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <FormSection title="La règle">
          <TextField label={LABELS.label} required value={data.label} error={errors.label} placeholder="Internet Voo" onChange={(event) => set({ label: event.target.value })} />
          <div className="ui-form-row">
            <TextField
              label={LABELS.position}
              type="number"
              value={data.position}
              error={errors.position}
              hint="La première règle qui correspond gagne."
              onChange={(event) => set({ position: event.target.value })}
            />
            <TextField
              label={LABELS.confidence}
              type="number"
              min={0}
              max={100}
              value={data.confidence}
              error={errors.confidence}
              onChange={(event) => set({ confidence: event.target.value })}
            />
          </div>
          <CheckboxField label="Règle active" hint="Une règle inactive ne propose plus rien." checked={data.active} onChange={(event) => set({ active: event.target.checked })} />
        </FormSection>
        <FormSection
          title="Quand la ligne ressemble à…"
          hint="Tous les critères remplis doivent correspondre. Il en faut au moins un : une règle sans critère s’appliquerait à tout."
        >
          <TextField label="IBAN de la contrepartie" value={data.counterpartyIban} onChange={(event) => set({ counterpartyIban: event.target.value })} />
          <TextField
            label="Le nom du tiers contient"
            value={data.counterpartyNameContains}
            placeholder="VOO"
            onChange={(event) => set({ counterpartyNameContains: event.target.value })}
          />
          <TextField label="La communication contient" value={data.communicationContains} onChange={(event) => set({ communicationContains: event.target.value })} />
          <ChoiceField
            label={LABELS.direction}
            options={[{ value: '', label: 'Les deux' }, ...directions]}
            value={data.direction}
            error={errors.direction}
            onChange={(direction) => set({ direction })}
          />
          <div className="ui-form-row">
            <MoneyField label="Montant minimum" value={data.minAmount} onChange={(event) => set({ minAmount: event.target.value })} />
            <MoneyField label="Montant maximum" value={data.maxAmount} onChange={(event) => set({ maxAmount: event.target.value })} />
          </div>
          <SearchableSelect
            label="Compte de trésorerie"
            clearable
            options={cashAccounts}
            value={data.cashAccountId}
            placeholder="Tous les comptes"
            hint="Limite la règle aux lignes de ce compte. Ne suffit pas seul : ajoute un autre critère."
            onChange={(cashAccountId) => set({ cashAccountId })}
          />
        </FormSection>
        <FormSection title="… proposer cette affectation" hint="Tu acceptes ou refuses chaque proposition dans « À affecter ».">
          <SearchableSelect
            label={LABELS.generalAccount}
            required
            options={accounts}
            value={data.generalAccountId}
            error={errors.generalAccount}
            placeholder="Chercher un compte…"
            onChange={(generalAccountId) => set({ generalAccountId })}
          />
          <ChoiceField label={LABELS.legalEntity} options={entities} value={data.legalEntityId} error={errors.legalEntity} onChange={(legalEntityId) => set({ legalEntityId })} />
          <SearchableSelect label="Pôle" clearable options={teams} value={data.teamId} placeholder="Aucun pôle" onChange={(teamId) => set({ teamId })} />
          <SearchableSelect
            label="Événement"
            clearable
            options={events}
            value={data.eventId}
            placeholder="Aucun événement"
            hint="Pour une formation : la recette sera proposée avec son événement."
            onChange={(eventId) => set({ eventId })}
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
