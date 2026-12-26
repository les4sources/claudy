// ENREGISTRER une facture de vente sans réservation, ou une note de crédit.
// Rendu par `Finance::SalesInvoicesController#new`.
import { Head } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { SalesInvoiceForm, type SalesInvoiceFormProps } from '../../../components/sales_invoices/SalesInvoiceForm'
import { PageHeader } from '../../../components/ui'

export type Props = SalesInvoiceFormProps & { guide: GuideProps }

export default function New({ guide, ...form }: Props) {
  const title = form.invoice.kind === 'credit_note' ? 'Nouvelle note de crédit' : 'Nouvelle facture de vente'
  return (
    <>
      <Head title={title} />
      <PageHeader dense crumbs={[{ label: 'Ventes', href: form.cancelUrl }, { label: title }]} title={title} />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <SalesInvoiceForm {...form} />
      </div>
    </>
  )
}
