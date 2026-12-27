import { Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { centsToInput, isUnreadable, toCents } from '../../utils/money'
import {
  Button,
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

export type FixedAssetFormProps = {
  asset: {
    name: string
    legalEntityId: string
    teamId: string
    generalAccountId: string
    depreciationAccountId: string
    expenseAccountId: string
    acquiredOn: string
    usefulLifeYears: string
    disposedOn: string
    notes: string
    acquisitionCents: number | null
    priorDepreciationCents: number | null
  }
  entities: SelectOption[]
  teams: SelectOption[]
  accounts: { asset: SelectOption[]; depreciation: SelectOption[]; expense: SelectOption[] }
  defaultExpenseCode: string
  urls: { index: string; create: string; update: string | null; destroy: string | null }
}

const LABELS = {
  name: 'Désignation',
  legalEntity: 'Structure propriétaire',
  acquiredOn: 'Acquis le',
  acquisitionCents: 'Valeur d’acquisition',
  usefulLifeYears: 'Durée (années)',
  priorDepreciationCents: 'Déjà amorti avant Claudy',
  generalAccount: 'Compte d’immobilisation',
  depreciationAccount: 'Compte d’amortissements',
  expenseAccount: 'Compte de dotation',
  disposedOn: 'Sorti le',
  base: 'Le bien',
}

// Un bien du registre. Son achat est déjà au grand livre : ici, on dit sur
// combien d'années son coût se répartit.
export function FixedAssetForm({ asset, entities, teams, accounts, defaultExpenseCode, urls }: FixedAssetFormProps) {
  const { acquisitionCents, priorDepreciationCents, ...fields } = asset
  const form = useForm({ ...fields, acquisition: centsToInput(acquisitionCents), priorDepreciation: centsToInput(priorDepreciationCents) })
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const set = (change: Partial<typeof data>) => form.setData((before) => ({ ...before, ...change }))

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (isUnreadable(data.acquisition) || isUnreadable(data.priorDepreciation)) return
    form.transform((all) => ({
      fixed_asset: {
        name: all.name,
        legal_entity_id: all.legalEntityId,
        team_id: all.teamId,
        general_account_id: all.generalAccountId,
        depreciation_account_id: all.depreciationAccountId,
        expense_account_id: all.expenseAccountId,
        acquired_on: all.acquiredOn,
        acquisition: centsToInput(toCents(all.acquisition)),
        useful_life_years: all.usefulLifeYears,
        prior_depreciation: centsToInput(toCents(all.priorDepreciation)),
        disposed_on: all.disposedOn,
        notes: all.notes,
      },
    }))
    if (urls.update) form.patch(urls.update, { preserveScroll: true })
    else form.post(urls.create, { preserveScroll: true })
  }

  return (
    <>
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <FormSection title="Le bien">
          <TextField
            label={LABELS.name}
            required
            value={data.name}
            error={errors.name}
            placeholder="Poêle à bois de la grange"
            onChange={(event) => set({ name: event.target.value })}
          />
          <ChoiceField label={LABELS.legalEntity} options={entities} value={data.legalEntityId} error={errors.legalEntity} onChange={(legalEntityId) => set({ legalEntityId })} />
          <SearchableSelect
            label="Pôle qui l’utilise"
            clearable
            options={teams}
            value={data.teamId}
            placeholder="Aucun"
            hint="La dotation lui sera imputée, comme une charge du pôle."
            onChange={(teamId) => set({ teamId })}
          />
        </FormSection>
        <FormSection
          title="Valeur et durée"
          hint="Amortissement linéaire, au prorata des mois : un bien acheté en septembre prend quatre mois de dotation la première année."
        >
          <div className="ui-form-row">
            <DateField label={LABELS.acquiredOn} required value={data.acquiredOn} error={errors.acquiredOn} onChange={(event) => set({ acquiredOn: event.target.value })} />
            <TextField
              label={LABELS.usefulLifeYears}
              required
              type="number"
              min={1}
              max={100}
              value={data.usefulLifeYears}
              error={errors.usefulLifeYears}
              onChange={(event) => set({ usefulLifeYears: event.target.value })}
            />
          </div>
          <MoneyField
            label={LABELS.acquisitionCents}
            required
            value={data.acquisition}
            error={errors.acquisitionCents}
            placeholder="4 800"
            onChange={(event) => set({ acquisition: event.target.value })}
          />
          <MoneyField
            label={LABELS.priorDepreciationCents}
            value={data.priorDepreciation}
            error={errors.priorDepreciationCents}
            placeholder="0"
            hint="Ce qui figure déjà au compte d’amortissements au moment où le bien entre au registre."
            onChange={(event) => set({ priorDepreciation: event.target.value })}
          />
        </FormSection>
        <FormSection title="Les comptes">
          <SearchableSelect
            label={LABELS.generalAccount}
            options={accounts.asset}
            value={data.generalAccountId}
            error={errors.generalAccount}
            placeholder="Chercher un compte…"
            hint="Où le bien est à l’actif (240000 pour le mobilier)."
            onChange={(generalAccountId) => set({ generalAccountId })}
          />
          <SearchableSelect
            label={LABELS.depreciationAccount}
            options={accounts.depreciation}
            value={data.depreciationAccountId}
            error={errors.depreciationAccount}
            placeholder="Chercher un compte…"
            hint="Où s’accumulent les amortissements (240001 pour le mobilier)."
            onChange={(depreciationAccountId) => set({ depreciationAccountId })}
          />
          <SearchableSelect
            label={LABELS.expenseAccount}
            options={accounts.expense}
            value={data.expenseAccountId}
            error={errors.expenseAccount}
            placeholder="Chercher un compte…"
            hint={`La charge de l’année (${defaultExpenseCode}).`}
            onChange={(expenseAccountId) => set({ expenseAccountId })}
          />
        </FormSection>
        <FormSection title="Sortie et notes">
          <DateField
            label={LABELS.disposedOn}
            value={data.disposedOn}
            error={errors.disposedOn}
            hint="Vendu, cassé, donné. Plus aucune dotation après cette date."
            onChange={(event) => set({ disposedOn: event.target.value })}
          />
          <TextArea label="Notes" rows={2} value={data.notes} placeholder="Facture, fournisseur, où il se trouve…" onChange={(event) => set({ notes: event.target.value })} />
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
