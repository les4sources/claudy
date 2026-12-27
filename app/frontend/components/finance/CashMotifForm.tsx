import { Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { Button, CheckboxField, ChoiceField, FormActions, FormErrors, FormSection, SearchableSelect, TextField, UnsavedGuard, type SelectOption } from '../ui'

export type CashMotifFormProps = {
  motif: {
    label: string
    direction: string
    position: string
    generalAccountId: string
    legalEntityId: string
    teamId: string
    active: boolean
  }
  directions: SelectOption[]
  accounts: SelectOption[]
  entities: SelectOption[]
  teams: SelectOption[]
  urls: { index: string; update: string | null }
}

const LABELS = { label: 'Libellé', direction: 'Sens', position: 'Ordre', generalAccount: 'Compte général', legalEntity: 'Structure', base: 'Le motif' }

// Un motif de la feuille de caisse : ce qu'on choisit à la saisie, et où la
// ligne va se ranger.
export function CashMotifForm({ motif, directions, accounts, entities, teams, urls }: CashMotifFormProps) {
  const form = useForm(motif)
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const set = (change: Partial<typeof data>) => form.setData((before) => ({ ...before, ...change }))

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform((all) => ({
      cash_motif: {
        label: all.label,
        direction: all.direction,
        position: all.position,
        general_account_id: all.generalAccountId,
        legal_entity_id: all.legalEntityId,
        team_id: all.teamId,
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
        <FormSection title="Le motif">
          <TextField label={LABELS.label} required value={data.label} error={errors.label} placeholder="Bar" onChange={(event) => set({ label: event.target.value })} />
          <ChoiceField
            label={LABELS.direction}
            options={directions}
            value={data.direction}
            error={errors.direction}
            hint="« Les deux » ne sert que si le sens dépend vraiment de la ligne."
            onChange={(direction) => set({ direction })}
          />
          <TextField
            label={LABELS.position}
            type="number"
            min={0}
            value={data.position}
            error={errors.position}
            hint="Sa place dans la liste de saisie, le plus fréquent en premier."
            onChange={(event) => set({ position: event.target.value })}
          />
          <CheckboxField label="Motif actif" hint="Un motif inactif n’est plus proposé à la saisie." checked={data.active} onChange={(event) => set({ active: event.target.checked })} />
        </FormSection>
        <FormSection title="Où va la ligne" hint="Sans compte général, le motif n’affecterait rien : il est refusé.">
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
