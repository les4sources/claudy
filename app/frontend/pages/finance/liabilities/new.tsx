// Nouvelle dette ou litige. Rendu par `Finance::LiabilitiesController#new`.
import { Head } from '@inertiajs/react'

import { LiabilityForm, type LiabilityFormProps } from '../../../components/finance/LiabilityForm'
import { PageHeader } from '../../../components/ui'

export default function New(props: LiabilityFormProps) {
  return (
    <>
      <Head title="Nouvelle dette ou litige" />
      <PageHeader dense crumbs={[{ label: 'Dettes et litiges', href: props.urls.index }, { label: 'Nouvelle dette ou litige' }]} title="Nouvelle dette ou litige" />
      <LiabilityForm {...props} />
    </>
  )
}
