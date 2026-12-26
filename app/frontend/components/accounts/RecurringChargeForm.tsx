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
  TextField,
  UnsavedGuard,
  type SelectOption,
} from '../ui'

export type RecurringChargeFormProps = {
  charge: {
    label: string
    appliesTo: string
    memberAccountId: string
    basis: string
    flow: string
    amountCents: number | null
    rateKey: string
    splitRateKey: string
    splitLabel: string
    startsOn: string
    endsOn: string
    active: boolean
  }
  scopes: SelectOption[]
  bases: SelectOption[]
  flows: SelectOption[]
  accounts: SelectOption[]
  rates: SelectOption[]
  urls: { index: string; update: string | null }
}

const LABELS = {
  label: 'Libellé',
  appliesTo: 'Appliquer à',
  memberAccountId: 'Compte',
  basis: 'Base de calcul',
  flow: 'Canal',
  amount: 'Montant',
  rateKey: 'Tarif',
  startsOn: 'À partir du',
  endsOn: 'Jusqu’au',
  base: 'Le montant',
}

const SOURCES = [
  { value: 'amount', label: 'Un montant fixe' },
  { value: 'rate', label: 'Un tarif' },
]

// Une charge posée une fois, générée chaque mois. Elle vise UN compte ou un
// groupe de ménages, et vaut UN montant ou un tarif daté : seul le champ choisi
// se montre, et lui seul part.
export function RecurringChargeForm({ charge, scopes, bases, flows, accounts, rates, urls }: RecurringChargeFormProps) {
  const { amountCents, ...fields } = charge
  const form = useForm({ ...fields, amount: centsToInput(amountCents), source: charge.rateKey ? 'rate' : 'amount', split: charge.splitRateKey !== '' })
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const set = (change: Partial<typeof data>) => {
    form.setData((before) => ({ ...before, ...change }))
    form.clearErrors(...(Object.keys(change) as (keyof typeof data)[]))
  }

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (data.source === 'amount' && isUnreadable(data.amount)) return
    form.transform((all) => ({
      recurring_charge: {
        label: all.label,
        applies_to: all.appliesTo,
        member_account_id: all.appliesTo === 'account' ? all.memberAccountId : '',
        basis: all.basis,
        flow: all.flow,
        amount_euros: all.source === 'amount' ? centsToInput(toCents(all.amount)) : '',
        rate_key: all.source === 'rate' ? all.rateKey : '',
        split_rate_key: all.split ? all.splitRateKey : '',
        split_label: all.split ? all.splitLabel : '',
        starts_on: all.startsOn,
        ends_on: all.endsOn,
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
            placeholder="Cagnotte, forfait dôme…"
            hint="C’est ce qui s’affiche sur le décompte."
            onChange={(event) => set({ label: event.target.value })}
          />
          <ChoiceField
            label={LABELS.appliesTo}
            options={scopes}
            value={data.appliesTo}
            error={errors.appliesTo}
            hint={data.appliesTo === 'account' ? undefined : 'Le groupe est relu à chaque génération : un ménage créé plus tard est couvert sans rien faire.'}
            onChange={(appliesTo) => set({ appliesTo })}
          />
          {data.appliesTo === 'account' && (
            <SearchableSelect
              label={LABELS.memberAccountId}
              required
              clearable
              options={accounts}
              value={data.memberAccountId}
              error={errors.memberAccountId}
              placeholder="Chercher un compte…"
              onChange={(memberAccountId) => set({ memberAccountId })}
            />
          )}
          <SearchableSelect
            label={LABELS.flow}
            clearable
            options={flows}
            value={data.flow}
            error={errors.flow}
            placeholder="Aucun"
            hint="Le poste du compte où la charge se range."
            onChange={(flow) => set({ flow })}
          />
        </FormSection>
        <FormSection title="Le montant" hint="Un tarif suit ses dates : recalculer un mois passé reprend sa valeur de ce mois-là.">
          <ChoiceField label="La charge vaut" options={SOURCES} value={data.source} onChange={(source) => set({ source })} />
          {data.source === 'amount' ? (
            <MoneyField label={LABELS.amount} required value={data.amount} placeholder="0,00" onChange={(event) => set({ amount: event.target.value })} />
          ) : (
            <SearchableSelect
              label={LABELS.rateKey}
              required
              clearable
              options={rates}
              value={data.rateKey}
              error={errors.rateKey}
              placeholder="Chercher un tarif…"
              onChange={(rateKey) => set({ rateKey })}
            />
          )}
          <ChoiceField label={LABELS.basis} options={bases} value={data.basis} error={errors.basis} onChange={(basis) => set({ basis })} />
          <CheckboxField
            label="Scinder la charge en deux lignes"
            hint="Une part du montant se montre à part sur le décompte, tant que son tarif est en vigueur."
            checked={data.split}
            onChange={(event) => set({ split: event.target.checked })}
          />
          {data.split && (
            <div className="ui-form-row">
              <SearchableSelect
                label="Tarif de la part à part"
                clearable
                options={rates}
                value={data.splitRateKey}
                placeholder="Chercher un tarif…"
                onChange={(splitRateKey) => set({ splitRateKey })}
              />
              <TextField label="Son libellé" value={data.splitLabel} placeholder="Balançoire" onChange={(event) => set({ splitLabel: event.target.value })} />
            </div>
          )}
        </FormSection>
        <FormSection title="La période">
          <div className="ui-form-row">
            <DateField label={LABELS.startsOn} required value={data.startsOn} error={errors.startsOn} onChange={(event) => set({ startsOn: event.target.value })} />
            <DateField label={LABELS.endsOn} value={data.endsOn} error={errors.endsOn} onChange={(event) => set({ endsOn: event.target.value })} />
          </div>
          <CheckboxField label="Charge active" checked={data.active} onChange={(event) => set({ active: event.target.checked })} />
        </FormSection>
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            {urls.update ? 'Enregistrer' : 'Créer la charge'}
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.index}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
