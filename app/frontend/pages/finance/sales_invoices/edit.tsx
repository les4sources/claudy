// CORRIGER une facture de vente sans réservation. Rendu par
// `Finance::SalesInvoicesController#edit`.
import { Head } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { SalesInvoiceForm, type SalesInvoiceFormProps } from '../../../components/sales_invoices/SalesInvoiceForm'
import { Notice, PageHeader } from '../../../components/ui'

export type Props = SalesInvoiceFormProps & { guide: GuideProps }

export default function Edit({ guide, ...form }: Props) {
  const { title, posted } = form.invoice
  return (
    <>
      <Head title={`Modifier : ${title}`} />
      <PageHeader dense crumbs={[{ label: title, href: form.cancelUrl }, { label: 'Modifier' }]} title="Modifier la facture" phrase={title} />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {posted && (
          <Notice tone="todo" title="Cette facture est au journal Ventes">
            Changer le client, la structure, le numéro, la date, le montant ou les lignes contre-passe l’écriture à sa date et en passe une nouvelle. Une note ou un PDF ne touchent pas au
            grand livre.
          </Notice>
        )}
        <SalesInvoiceForm {...form} />
      </div>
    </>
  )
}
