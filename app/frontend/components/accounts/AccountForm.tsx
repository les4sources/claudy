import { Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { centsToInput, isUnreadable, toCents } from '../../utils/money'
import { shortName } from '../../utils/short_name'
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

export type AccountFormProps = {
  account: {
    name: string
    kind: string
    householdId: string
    humanId: string
    contactEmail: string
    openingBalanceCents: number
    openingBalanceOn: string
    active: boolean
    onBarSheet: boolean
  }
  kinds: SelectOption[]
  households: SelectOption[]
  people: { id: number; name: string; inactive: boolean }[]
  urls: { index: string; show: string | null }
}

const LABELS = {
  name: 'Nom affiché',
  kind: 'Type de compte',
  householdId: 'Ménage',
  humanId: 'Personne',
  contactEmail: 'Email de contact',
  openingBalance: 'Solde d’ouverture',
  openingBalanceOn: 'Date du solde d’ouverture',
}

// Un compte est ancré sur UNE seule chose : un ménage, une personne, ou rien
// (une entité). Seul le champ du type choisi se montre.
export function AccountForm({ account, kinds, households, people, urls }: AccountFormProps) {
  const { openingBalanceCents, ...fields } = account
  const form = useForm({ ...fields, openingBalance: openingBalanceCents === 0 ? '' : centsToInput(openingBalanceCents) })
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const set = (change: Partial<typeof data>) => {
    form.setData((before) => ({ ...before, ...change }))
    form.clearErrors(...(Object.keys(change) as (keyof typeof data)[]))
  }

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (isUnreadable(data.openingBalance)) return
    form.transform((all) => ({
      member_account: {
        name: all.name,
        kind: all.kind,
        household_id: all.householdId,
        human_id: all.humanId,
        contact_email: all.contactEmail,
        opening_balance_euros: centsToInput(toCents(all.openingBalance) ?? 0),
        opening_balance_on: all.openingBalanceOn,
        active: all.active ? '1' : '0',
        on_bar_sheet: all.onBarSheet ? '1' : '0',
      },
    }))
    if (urls.show) form.patch(urls.show, { preserveScroll: true })
    else form.post(urls.index, { preserveScroll: true })
  }

  return (
    <>
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <FormSection title="À qui est ce compte">
          <ChoiceField label={LABELS.kind} options={kinds} value={data.kind} error={errors.kind} onChange={(kind) => set({ kind })} />
          {data.kind === 'household' && (
            <SearchableSelect
              label={LABELS.householdId}
              options={households}
              value={data.householdId}
              error={errors.householdId}
              placeholder="Chercher un ménage…"
              clearable
              onChange={(householdId) => set({ householdId })}
            />
          )}
          {data.kind === 'human' && (
            <SearchableSelect
              label={LABELS.humanId}
              options={people.map((person) => ({ value: person.id, label: `${shortName(person, people)}${person.inactive ? ' (inactif·ve)' : ''}` }))}
              value={data.humanId}
              error={errors.humanId}
              placeholder="Chercher une personne…"
              clearable
              onChange={(humanId) => set({ humanId })}
            />
          )}
          <TextField
            label={LABELS.name}
            required
            value={data.name}
            error={errors.name}
            hint="Il reste lisible même si la personne quitte l’équipe : il ne dépend pas de sa fiche."
            onChange={(event) => set({ name: event.target.value })}
          />
          <TextField
            label={LABELS.contactEmail}
            type="email"
            value={data.contactEmail}
            error={errors.contactEmail}
            hint="Les décomptes partent à cette adresse."
            onChange={(event) => set({ contactEmail: event.target.value })}
          />
        </FormSection>
        <FormSection title="Solde d’ouverture" hint="Ce que le compte devait déjà avant d’exister dans Claudy. Positif : dû par le compte.">
          <div className="ui-form-row">
            <MoneyField
              label={LABELS.openingBalance}
              value={data.openingBalance}
              error={errors.openingBalanceCents}
              placeholder="0"
              onChange={(event) => set({ openingBalance: event.target.value })}
            />
            <DateField
              label={LABELS.openingBalanceOn}
              value={data.openingBalanceOn}
              error={errors.openingBalanceOn}
              onChange={(event) => set({ openingBalanceOn: event.target.value })}
            />
          </div>
        </FormSection>
        <FormSection title="Où il apparaît">
          <CheckboxField label="Compte actif" checked={data.active} onChange={(event) => set({ active: event.target.checked })} />
          <CheckboxField
            label="Colonne sur la fiche du bar"
            hint="Décoche pour un compte actif qui ne consomme pas au bar : il n’aura pas de colonne sur la fiche à imprimer, et reste encodable dans les fiches papier."
            checked={data.onBarSheet}
            onChange={(event) => set({ onBarSheet: event.target.checked })}
          />
        </FormSection>
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            {urls.show ? 'Enregistrer' : 'Créer le compte'}
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.show ?? urls.index}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
