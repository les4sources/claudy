// L'IBAN d'un compte en banque. Rendu par `Finance::CashAccountsController#edit`.
import { Head, Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { Button, Facts, FormActions, FormErrors, FormSection, PageHeader, TextField, UnsavedGuard } from '../../../components/ui'

export type Props = {
  name: string
  kindLabel: string
  entityName: string | null
  generalAccount: string
  iban: string
  urls: { index: string; update: string }
}

export default function Edit({ name, kindLabel, entityName, generalAccount, iban, urls }: Props) {
  const form = useForm({ iban })
  const errors = form.errors as Record<string, string | undefined>

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform((data) => ({ cash_account: data }))
    form.patch(urls.update, { preserveScroll: true })
  }

  return (
    <>
      <Head title={`IBAN : ${name}`} />
      <PageHeader dense crumbs={[{ label: 'Comptes de trésorerie', href: urls.index }, { label: name }]} title={name} />
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={{ iban: 'IBAN' }} />
        <FormSection title="Le compte">
          <Facts
            items={[
              { label: 'Nature', value: kindLabel },
              { label: 'Structure', value: entityName },
              { label: 'Compte général', value: generalAccount },
            ]}
          />
        </FormSection>
        <FormSection title="Son IBAN" hint="Il relie les relevés CODA et les exports Beobank à ce compte. Deux comptes ne portent jamais le même IBAN.">
          <TextField
            label="IBAN"
            autoComplete="off"
            spellCheck={false}
            placeholder="BE00 0000 0000 0000"
            value={form.data.iban}
            error={errors.iban}
            hint="Les espaces sont libres. Laisse vide pour retirer l’IBAN."
            onChange={(event) => form.setData('iban', event.target.value)}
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
