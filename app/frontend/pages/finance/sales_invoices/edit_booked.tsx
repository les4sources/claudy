// CORRIGER la facture d'une réservation. Ce qu'elle facture ne se change pas :
// c'est ce lien qui empêche de la facturer deux fois. Rendu par
// `Finance::SalesInvoicesController#edit`.
import { Head } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { BookedInvoiceForm, type BookedInvoiceFormProps } from '../../../components/sales_invoices/BookedInvoiceForm'
import { Notice, PageHeader } from '../../../components/ui'

export type Props = BookedInvoiceFormProps & { guide: GuideProps }

export default function EditBooked({ guide, ...form }: Props) {
  const { title, allocated } = form.invoice
  return (
    <>
      <Head title={`Modifier : ${title}`} />
      <PageHeader dense crumbs={[{ label: title, href: form.cancelUrl }, { label: 'Modifier' }]} title="Modifier la facture" phrase={title} />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {allocated && (
          <Notice tone="todo" title="Des lignes bancaires sont affectées sur cette facture">
            Si tu changes le montant, son statut se recalcule sur ces affectations.
          </Notice>
        )}
        <BookedInvoiceForm {...form} />
      </div>
    </>
  )
}
