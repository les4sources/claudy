import { Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { Button, CheckboxField, ChoiceField, FormActions, FormErrors, FormSection, SearchableSelect, TextField, UnsavedGuard, type SelectOption } from '../ui'

export type GeneralAccountFormProps = {
  account: { code: string; name: string; klass: string; nature: string; reconcilable: boolean; longTerm: boolean; active: boolean }
  natures: SelectOption[]
  natureByClass: { klass: string; nature: string }[]
  urls: { index: string; account: string | null }
}

const LABELS = { code: 'Numéro', name: 'Nom', klass: 'Classe', nature: 'Nature', base: 'Le compte' }

// Un compte du plan. Sa classe se lit dans le premier chiffre de son numéro : à
// la création elle suit la frappe, et la nature avec elle. On peut les corriger.
export function GeneralAccountForm({ account, natures, natureByClass, urls }: GeneralAccountFormProps) {
  const form = useForm(account)
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const set = (change: Partial<typeof data>) => form.setData((before) => ({ ...before, ...change }))

  const typeCode = (code: string) => {
    const read = natureByClass.find(({ klass }) => klass === code.trim()[0])
    const known = data.code.trim()[0] === code.trim()[0]
    set(read && !known && !urls.account ? { code, ...read } : { code })
  }

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform((all) => ({
      general_account: {
        code: all.code,
        name: all.name,
        klass: all.klass,
        nature: all.nature,
        reconcilable: all.reconcilable ? '1' : '0',
        long_term: all.longTerm ? '1' : '0',
        active: all.active ? '1' : '0',
      },
    }))
    if (urls.account) form.patch(urls.account, { preserveScroll: true })
    else form.post(urls.index, { preserveScroll: true })
  }

  return (
    <>
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <FormSection title="Le compte">
          <div className="ui-form-row">
            <TextField label={LABELS.code} required inputMode="numeric" value={data.code} error={errors.code} placeholder="613000" onChange={(event) => typeCode(event.target.value)} />
            <TextField label={LABELS.name} required value={data.name} error={errors.name} placeholder="Honoraires" onChange={(event) => set({ name: event.target.value })} />
          </div>
          <SearchableSelect
            label={LABELS.klass}
            options={natureByClass.map(({ klass }) => ({ value: klass, label: `Classe ${klass}` }))}
            value={data.klass}
            error={errors.klass}
            hint="C’est le premier chiffre du numéro."
            onChange={(klass) => set({ klass })}
          />
          <ChoiceField
            label={LABELS.nature}
            options={natures}
            value={data.nature}
            error={errors.nature}
            hint="En classe 4, un compte peut être une créance (actif) ou une dette (passif) : vérifie."
            onChange={(nature) => set({ nature })}
          />
        </FormSection>
        <FormSection title="Son usage">
          <CheckboxField
            label="Lettrable"
            hint="On suit ses lignes une à une, jusqu’à pointer chaque facture avec ce qui la paie."
            checked={data.reconcilable}
            onChange={(event) => set({ reconcilable: event.target.checked })}
          />
          <CheckboxField
            label="Prêt à long terme"
            hint="Il ne compte pas dans « Peut-on dépenser ? »."
            checked={data.longTerm}
            onChange={(event) => set({ longTerm: event.target.checked })}
          />
          <CheckboxField label="Compte actif" hint="Un compte inactif n’est plus proposé dans les listes." checked={data.active} onChange={(event) => set({ active: event.target.checked })} />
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
