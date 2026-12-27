// ENCODER une facture d'achat ou une note de crédit : à la main, depuis un mail
// de compta@, ou depuis une échéance qu'elle soldera. Rendu par
// `Finance::PurchaseInvoicesController#new`.
import { Head } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { InvoiceForm, type InvoiceFormProps } from '../../../components/purchase_invoices/InvoiceForm'
import { Notice, PageHeader } from '../../../components/ui'

export type Props = InvoiceFormProps & {
  guide: GuideProps
  source: { sender: string; received: string; filename: string; url: string } | null
  deadline: { title: string; entity: string } | null
}

export default function New({ guide, source, deadline, ...form }: Props) {
  const title = form.invoice.kind === 'credit_note' ? 'Nouvelle note de crédit fournisseur' : 'Nouvelle facture d’achat'
  return (
    <>
      <Head title={title} />
      <PageHeader dense crumbs={[{ label: 'Achats', href: form.cancelUrl }, { label: title }]} title={title} />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {source && (
          <Notice>
            Pré-remplie depuis le mail de <strong>{source.sender}</strong> ({source.received}), pièce <strong>{source.filename}</strong>. Relis chaque champ : c’est une proposition, pas une
            vérification. <a href={source.url}>Revoir le mail</a>
          </Notice>
        )}
        {deadline && (
          <Notice>
            Cette facture sera liée à l’échéance <strong>{deadline.title}</strong> ({deadline.entity}) : elle la soldera quand elle sera payée.
          </Notice>
        )}
        <InvoiceForm {...form} />
      </div>
    </>
  )
}
