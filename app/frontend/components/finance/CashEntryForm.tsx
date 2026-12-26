import { Head, Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { centsToInput, isUnreadable, toCents } from '../../utils/money'
import {
  Button,
  Card,
  DateField,
  FormActions,
  FormErrors,
  MoneyField,
  PageHeader,
  SearchableSelect,
  TextField,
  UnsavedGuard,
  type SelectOption,
} from '../ui'
import { PageGuide, type GuideProps } from './PageGuide'

export type CashEntryFormProps = {
  guide: GuideProps
  entry: {
    cashAccountId: string
    entryDate: string
    amountCents: number | null
    label: string
    counterpartyName: string
    counterpartyIban: string
    communication: string
  }
  accounts: SelectOption[]
  urls: { save: string; back: string }
}

const LABELS = { cashAccount: 'Compte de trésorerie', entryDate: 'Date d’opération', amount: 'Montant', amountCents: 'Montant', label: 'Libellé', base: 'La ligne' }

// Encoder une ligne à la main, ou en corriger une. L'essentiel des lignes
// arrive par les relevés bancaires et Stripe.
export function CashEntryForm({ title, isNew, guide, entry, accounts, urls }: CashEntryFormProps & { title: string; isNew: boolean }) {
  const { amountCents, ...fields } = entry
  const form = useForm({ ...fields, amount: centsToInput(amountCents) })
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const text = (name: 'label' | 'counterpartyName' | 'counterpartyIban' | 'communication') => ({
    value: data[name],
    error: errors[name],
    onChange: (event: { target: { value: string } }) => form.setData(name, event.target.value),
  })

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (isUnreadable(data.amount)) return
    form.transform((all) => ({
      cash_entry: {
        cash_account_id: all.cashAccountId,
        entry_date: all.entryDate,
        amount: centsToInput(toCents(all.amount)),
        label: all.label,
        counterparty_name: all.counterpartyName,
        counterparty_iban: all.counterpartyIban,
        communication: all.communication,
      },
    }))
    if (isNew) form.post(urls.save, { preserveScroll: true })
    else form.patch(urls.save, { preserveScroll: true })
  }

  return (
    <>
      <Head title={title} />
      <PageHeader dense title={title} />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <UnsavedGuard dirty={form.isDirty && !form.processing} />
        <Card title="Le mouvement">
          <form className="ui-form" onSubmit={submit}>
            <FormErrors errors={errors} labels={LABELS} />
            <div className="ui-form-row">
              <SearchableSelect
                label="Compte de trésorerie"
                required
                options={accounts}
                value={data.cashAccountId}
                placeholder="Chercher un compte…"
                error={errors.cashAccount}
                onChange={(id) => form.setData('cashAccountId', id)}
              />
              <DateField label="Date d’opération" required value={data.entryDate} error={errors.entryDate} onChange={(event) => form.setData('entryDate', event.target.value)} />
              <MoneyField
                label="Montant"
                required
                hint="Négatif pour un décaissement."
                value={data.amount}
                error={errors.amount ?? errors.amountCents}
                onChange={(event) => form.setData('amount', event.target.value)}
              />
            </div>
            <TextField label="Libellé" required {...text('label')} />
            <div className="ui-form-row">
              <TextField label="Tiers" {...text('counterpartyName')} />
              <TextField label="IBAN" {...text('counterpartyIban')} />
              <TextField label="Communication" {...text('communication')} />
            </div>
            <FormActions>
              <Button type="submit" variant="primary" loading={form.processing}>
                Enregistrer
              </Button>
              <Link className="ui-btn ui-btn-g" href={urls.back}>
                Annuler
              </Link>
            </FormActions>
          </form>
        </Card>
      </div>
    </>
  )
}
