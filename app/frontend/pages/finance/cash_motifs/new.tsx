// Nouveau motif. Rendu par `Finance::CashMotifsController#new`.
import { Head } from '@inertiajs/react'

import { CashMotifForm, type CashMotifFormProps } from '../../../components/finance/CashMotifForm'
import { PageHeader } from '../../../components/ui'

export default function New(props: CashMotifFormProps) {
  return (
    <>
      <Head title="Nouveau motif" />
      <PageHeader dense crumbs={[{ label: 'Motifs de caisse', href: props.urls.index }, { label: 'Nouveau motif' }]} title="Nouveau motif" />
      <CashMotifForm {...props} />
    </>
  )
}
