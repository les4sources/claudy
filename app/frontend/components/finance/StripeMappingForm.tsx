import { Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { Button, FormActions, FormErrors, FormSection, SearchableSelect, TextField, UnsavedGuard, type SelectOption } from '../ui'

export type StripeMappingFormProps = {
  mapping: { accountKey: string; category: string; generalAccountId: string; teamId: string; legalEntityId: string }
  accounts: SelectOption[]
  teams: SelectOption[]
  entities: SelectOption[]
  urls: { index: string; create: string; update: string | null }
}

const LABELS = { category: 'Catégorie', generalAccount: 'Compte général', accountKey: 'Compte Stripe', base: 'La correspondance' }

// Où va une catégorie de ventes Stripe. Une catégorie VIDE vaut « sans
// catégorie » : une catégorie comme une autre, pas un champ oublié.
export function StripeMappingForm({ mapping, accounts, teams, entities, urls }: StripeMappingFormProps) {
  const form = useForm(mapping)
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const set = (change: Partial<typeof data>) => form.setData((before) => ({ ...before, ...change }))

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform((all) => ({
      stripe_category_mapping: {
        account_key: all.accountKey,
        category: all.category,
        general_account_id: all.generalAccountId,
        team_id: all.teamId,
        legal_entity_id: all.legalEntityId,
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
        <FormSection title="La catégorie" hint="Une recette Stripe de cette catégorie ira au compte choisi, sans autre geste.">
          <TextField
            label={LABELS.category}
            value={data.category}
            error={errors.category}
            placeholder="pain, légumes, paniers…"
            hint="Écrite comme elle arrive avec le paiement. Laisse vide pour les ventes « sans catégorie »."
            onChange={(event) => set({ category: event.target.value })}
          />
        </FormSection>
        <FormSection title="Où elle va">
          <SearchableSelect
            label={LABELS.generalAccount}
            required
            options={accounts}
            value={data.generalAccountId}
            error={errors.generalAccount}
            placeholder="Chercher un compte…"
            onChange={(generalAccountId) => set({ generalAccountId })}
          />
          <SearchableSelect
            label="Pôle"
            clearable
            options={teams}
            value={data.teamId}
            placeholder="Sans pôle"
            hint="Dans le doute, laisse vide : une recette rangée dans le mauvais pôle est pire qu’une recette sans pôle."
            onChange={(teamId) => set({ teamId })}
          />
          <SearchableSelect
            label="Structure"
            clearable
            options={entities}
            value={data.legalEntityId}
            placeholder="Celle du compte Stripe"
            onChange={(legalEntityId) => set({ legalEntityId })}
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
