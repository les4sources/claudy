// Modifier un motif de caisse. Rendu par `Finance::CashMotifsController#edit`.
import { Head } from '@inertiajs/react'

import { CashMotifForm, type CashMotifFormProps } from '../../../components/finance/CashMotifForm'
import { PageHeader } from '../../../components/ui'

export default function Edit({ title, ...props }: CashMotifFormProps & { title: string }) {
  return (
    <>
      <Head title={`Modifier : ${title}`} />
      <PageHeader dense crumbs={[{ label: 'Motifs de caisse', href: props.urls.index }, { label: title }]} title={title} />
      <CashMotifForm {...props} />
    </>
  )
}
