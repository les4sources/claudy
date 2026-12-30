// ENREGISTRER la facture d'une réservation, depuis la file Facturation. Rendu
// par `Finance::SalesInvoicesController#new` (avec `kind` et `source_id`).
import { Head } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { AttachChoice, type AttachChoiceProps } from '../../../components/sales_invoices/AttachChoice'
import { BookedInvoiceForm, type BookedInvoiceFormProps } from '../../../components/sales_invoices/BookedInvoiceForm'
import { Card, Notice, PageHeader } from '../../../components/ui'

export type Props = BookedInvoiceFormProps & {
  guide: GuideProps
  existing: { options: AttachChoiceProps['options']; source: string; url: string }
  source: { label: string; dates: string | null; invoiced: { number: string; url: string } | null }
}

export default function NewBooked({ guide, source, existing, ...form }: Props) {
  const title = 'Enregistrer une facture'
  return (
    <>
      <Head title={title} />
      <PageHeader dense crumbs={[{ label: 'Facturation', href: form.cancelUrl }, { label: title }]} title={title} phrase={[source.label, source.dates].filter(Boolean).join(' · ')} />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {source.invoiced && (
          <Notice tone="todo" title="Déjà facturé">
            Cette réservation est rattachée à <a href={source.invoiced.url}>la facture {source.invoiced.number}</a>.
          </Notice>
        )}
        {!source.invoiced && existing.options.length > 0 && (
          <Card title="La facture est déjà dans Claudy ?" sub="Une facture OkiOki peut couvrir plusieurs réservations : choisis-la, rien n’est à recréer.">
            <AttachChoice label="Facture" placeholder="Numéro ou client…" options={existing.options} url={existing.url} data={(id) => ({ source: existing.source, sales_invoice_id: id })} />
          </Card>
        )}
        <BookedInvoiceForm {...form} />
      </div>
    </>
  )
}
