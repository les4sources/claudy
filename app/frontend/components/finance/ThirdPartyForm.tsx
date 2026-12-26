import { Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import {
  Button,
  CheckboxField,
  ChoiceField,
  Code,
  FormActions,
  FormErrors,
  FormSection,
  SearchableSelect,
  TextArea,
  TextField,
  UnsavedGuard,
  type SelectOption,
} from '../ui'

export type ThirdPartyFormProps = {
  thirdParty: {
    name: string
    kind: string
    iban: string
    vatNumber: string
    email: string
    humanId: string
    customerId: string
    notes: string
    active: boolean
  }
  code: string | null
  kinds: SelectOption[]
  humans: SelectOption[]
  customers: SelectOption[]
  urls: { index: string; update: string | null }
}

const LABELS = { name: 'Nom', kind: 'Type', iban: 'IBAN', vatNumber: 'N° de TVA', email: 'Email', code: 'Code comptable', base: 'Le tiers' }

// Un tiers. Son code comptable se dérive du nom à la création et ne se tape
// jamais : deux orthographes ne font pas deux fournisseurs.
export function ThirdPartyForm({ thirdParty, code, kinds, humans, customers, urls }: ThirdPartyFormProps) {
  const form = useForm(thirdParty)
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const set = (change: Partial<typeof data>) => form.setData((before) => ({ ...before, ...change }))

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform((all) => ({
      third_party: {
        name: all.name,
        kind: all.kind,
        iban: all.iban,
        vat_number: all.vatNumber,
        email: all.email,
        human_id: all.humanId,
        customer_id: all.customerId,
        notes: all.notes,
        active: all.active,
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
        <FormSection title="Le tiers">
          <TextField label={LABELS.name} required value={data.name} error={errors.name} autoComplete="off" onChange={(event) => set({ name: event.target.value })} />
          <p className="ui-hint">
            {code ? (
              <>
                Code comptable : <Code>{code}</Code>. Dérivé du nom à la création, il ne change plus : des écritures le portent.
              </>
            ) : (
              'Le code comptable sera dérivé du nom, comme dans la reprise Winbooks (« Antargaz Belgium » devient ANTARGAZBE).'
            )}
          </p>
          <ChoiceField label={LABELS.kind} options={kinds} value={data.kind} error={errors.kind} onChange={(kind) => set({ kind })} />
          <CheckboxField
            label="Actif"
            hint="Inactif, il quitte les listes de saisie ; ses écritures restent lisibles."
            checked={data.active}
            onChange={(event) => set({ active: event.target.checked })}
          />
        </FormSection>
        <FormSection
          title="Coordonnées"
          hint="L’IBAN sert à payer ses factures. Il est chiffré et ne s’affiche en entier qu’ici. Un numéro de TVA manquant ne bloque rien, il est signalé sur la liste."
        >
          <TextField label={LABELS.iban} value={data.iban} error={errors.iban} placeholder="BE68 5390 0754 7034" autoComplete="off" onChange={(event) => set({ iban: event.target.value })} />
          <div className="ui-form-row">
            <TextField label={LABELS.vatNumber} value={data.vatNumber} error={errors.vatNumber} placeholder="BE0123.456.789" autoComplete="off" onChange={(event) => set({ vatNumber: event.target.value })} />
            <TextField label={LABELS.email} type="email" value={data.email} error={errors.email} autoComplete="off" onChange={(event) => set({ email: event.target.value })} />
          </div>
        </FormSection>
        <FormSection title="Rattachement" hint="Facultatif : le lien avec un membre ou un client que Claudy connaît déjà.">
          <div className="ui-form-row">
            <SearchableSelect label="Membre" clearable options={humans} value={data.humanId} placeholder="Aucun membre" onChange={(humanId) => set({ humanId })} />
            <SearchableSelect label="Client" clearable options={customers} value={data.customerId} placeholder="Aucun client" onChange={(customerId) => set({ customerId })} />
          </div>
          <TextArea
            label="Notes"
            rows={3}
            value={data.notes}
            placeholder="Ce qu’il faut savoir avant de payer ou de facturer ce tiers."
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
