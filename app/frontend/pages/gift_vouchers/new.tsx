// Un bon vendu à l'accueil : liquide ou virement (la carte, c'est en ligne).
// Rendu par `GiftVouchersController#new` (`GiftVouchers::PageProps`).
import { Head, Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { Button, CheckboxField, ChoiceField, FormActions, FormErrors, MoneyField, PageHeader, TextArea, TextField, UnsavedGuard } from '../../components/ui'
import { toCents } from '../../utils/money'

export type Props = { minEuros: number; maxEuros: number; urls: { submit: string; index: string } }

const LABELS = {
  amountEuros: 'Montant',
  buyerName: 'Acheté par',
  buyerEmail: 'Son email',
  recipientName: 'Pour',
  message: 'Petit mot imprimé sur le bon',
  paymentMethod: 'Payé en',
  notes: 'Note interne',
}

export default function New({ minEuros, maxEuros, urls }: Props) {
  const form = useForm({ amountEuros: '50', buyerName: '', buyerEmail: '', recipientName: '', message: '', paymentMethod: 'cash', paidNow: true, notes: '' })
  const errors = form.errors as Record<string, string | undefined>
  type Field = Exclude<keyof typeof form.data, 'paidNow'>

  const bind = (field: Field) => ({
    label: LABELS[field],
    value: form.data[field],
    error: errors[field],
    onChange: (event: { target: { value: string } }) => {
      form.setData(field, event.target.value)
      form.clearErrors(field)
    },
  })

  const submit = (event: FormEvent) => {
    event.preventDefault()
    const cents = toCents(form.data.amountEuros)
    const found: Partial<Record<Field, string>> = {}
    if (cents === null || cents < minEuros * 100 || cents > maxEuros * 100) found.amountEuros = `Écris un montant entre ${minEuros} et ${maxEuros} €.`
    if (!form.data.buyerName.trim()) found.buyerName = 'Écris le nom de la personne qui achète.'
    if (!form.data.buyerEmail.includes('@')) found.buyerEmail = 'Le bon part à cette adresse : écris-la en entier.'
    form.clearErrors()
    if (Object.keys(found).length > 0) return form.setError(found as never)

    form.transform((data) => ({
      gift_voucher: {
        amount_euros: ((cents ?? 0) / 100).toFixed(2),
        buyer_name: data.buyerName,
        buyer_email: data.buyerEmail,
        recipient_name: data.recipientName,
        message: data.message,
        payment_method: data.paymentMethod,
        paid_now: data.paidNow ? '1' : '0',
        notes: data.notes,
      },
    }))
    form.post(urls.submit, { preserveScroll: true })
  }

  return (
    <>
      <Head title="Bon vendu à l’accueil" />
      <PageHeader
        crumbs={[{ label: 'Bons cadeaux', href: urls.index }, { label: 'Vendu à l’accueil' }]}
        title="Bon vendu à l’accueil"
        phrase="Il part par email à l’acheteur dès qu’il est payé."
      />
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <MoneyField {...bind('amountEuros')} hint={`Entre ${minEuros} et ${maxEuros} €.`} />
        <div className="ui-form-row">
          <TextField {...bind('buyerName')} autoComplete="off" />
          <TextField {...bind('buyerEmail')} type="email" autoComplete="off" />
        </div>
        <TextField {...bind('recipientName')} hint="Un prénom, si l’acheteur le donne." />
        <TextArea {...bind('message')} rows={2} hint="Facultatif, 400 caractères au plus." />
        <ChoiceField
          label={LABELS.paymentMethod}
          options={[
            { value: 'cash', label: 'Liquide' },
            { value: 'bank_transfer', label: 'Virement' },
          ]}
          value={form.data.paymentMethod}
          error={errors.paymentMethod}
          onChange={(value) => form.setData((data) => ({ ...data, paymentMethod: value, paidNow: value === 'cash' }))}
        />
        <CheckboxField
          label="Déjà encaissé : le bon est valable tout de suite"
          hint="Décoche pour un virement pas encore reçu ; tu le marqueras reçu depuis la fiche du bon."
          checked={form.data.paidNow}
          onChange={(event) => form.setData('paidNow', event.target.checked)}
        />
        <TextField {...bind('notes')} hint="Facultative, pour l’équipe." />
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            Créer le bon
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.index}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
