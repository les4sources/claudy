// Modifier un client. Rendu par `CustomersController#edit` (`Customers::PageProps`).
import { Head, Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import {
  Button,
  CheckboxField,
  ChoiceField,
  FormActions,
  FormErrors,
  FormSection,
  PageHeader,
  RichTextEditor,
  TextField,
  UnsavedGuard,
  type EditorUrls,
  type SelectOption,
} from '../../components/ui'

export type Props = {
  customer: {
    name: string
    firstName: string
    lastName: string
    email: string
    phone: string
    customerType: string
    organizationName: string
    vatNumber: string
    language: string
    internal: boolean
    notesHtml: string
  }
  types: SelectOption[]
  languages: SelectOption[]
  editor: EditorUrls
  urls: { index: string; show: string }
}

const LABELS = {
  firstName: 'Prénom',
  lastName: 'Nom',
  email: 'Email',
  phone: 'Téléphone',
  customerType: 'Type de client',
  organizationName: 'Nom de l’organisation',
  vatNumber: 'Numéro de TVA',
  language: 'Langue',
  base: 'Le client',
}

export default function Edit({ customer, types, languages, editor, urls }: Props) {
  const { name, notesHtml, ...fields } = customer
  const form = useForm({ ...fields, notes: notesHtml })
  const errors = form.errors as Record<string, string | undefined>
  type Field = Exclude<keyof typeof form.data, 'internal' | 'notes'>

  const set = (field: Field, value: string) => {
    form.setData((data) => ({ ...data, [field]: value }))
    form.clearErrors(field, 'base' as never)
  }
  const bind = (field: Field) => ({
    label: LABELS[field],
    value: form.data[field],
    error: errors[field],
    onChange: (event: { target: { value: string } }) => set(field, event.target.value),
  })

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform((data) => ({
      customer: {
        first_name: data.firstName,
        last_name: data.lastName,
        email: data.email,
        phone: data.phone,
        customer_type: data.customerType,
        organization_name: data.organizationName,
        vat_number: data.vatNumber,
        language: data.language,
        internal: data.internal ? '1' : '0',
        notes: data.notes,
      },
    }))
    form.patch(urls.show, { preserveScroll: true })
  }

  return (
    <>
      <Head title={`Modifier ${name}`} />
      <PageHeader crumbs={[{ label: 'Clients', href: urls.index }, { label: name, href: urls.show }, { label: 'Modifier' }]} title={name} />
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <FormSection title="Qui c’est" hint="Un nom ou un email suffit.">
          <ChoiceField label={LABELS.customerType} options={types} value={form.data.customerType} error={errors.customerType} onChange={(value) => set('customerType', value)} />
          {form.data.customerType === 'organization' && <TextField {...bind('organizationName')} />}
          <div className="ui-form-row">
            <TextField {...bind('firstName')} autoComplete="off" />
            <TextField {...bind('lastName')} autoComplete="off" />
          </div>
          <div className="ui-form-row">
            <TextField {...bind('email')} type="email" autoComplete="off" />
            <TextField {...bind('phone')} type="tel" autoComplete="off" />
          </div>
          <ChoiceField label={LABELS.language} options={languages} value={form.data.language} error={errors.language} onChange={(value) => set('language', value)} />
        </FormSection>
        <FormSection title="Facturation et accueil">
          <TextField {...bind('vatNumber')} />
          <CheckboxField
            label="Client interne"
            hint="Il occupe un lieu sans check-in ni check-out : ses séjours restent visibles, sans compter comme arrivées ou départs."
            checked={form.data.internal}
            onChange={(event) => form.setData('internal', event.target.checked)}
          />
        </FormSection>
        <FormSection title="Notes internes" hint="Pour le Pôle Accueil et le collectif, jamais pour le client.">
          <RichTextEditor label="Notes internes" initialHtml={notesHtml} onChange={(html) => form.setData('notes', html)} {...editor} />
        </FormSection>
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            Enregistrer
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.show}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
