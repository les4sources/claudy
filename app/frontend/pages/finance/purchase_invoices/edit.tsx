// CORRIGER une facture d'achat qui n'est pas encore comptabilisée. Rendu par
// `Finance::PurchaseInvoicesController#edit`.
import { Head } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { InvoiceForm, type InvoiceFormProps } from '../../../components/purchase_invoices/InvoiceForm'
import { PageHeader } from '../../../components/ui'

export default function Edit({ guide, ...form }: InvoiceFormProps & { guide: GuideProps }) {
  const title = form.invoice.kind === 'credit_note' ? 'Modifier la note de crédit' : 'Modifier la facture'
  return (
    <>
      <Head title={title} />
      <PageHeader dense crumbs={[{ label: form.invoice.title, href: form.cancelUrl }, { label: 'Modifier' }]} title={title} phrase={form.invoice.title} />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <InvoiceForm {...form} />
      </div>
    </>
  )
}
