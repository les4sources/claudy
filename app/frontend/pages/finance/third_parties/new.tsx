// Nouveau tiers. Rendu par `Finance::ThirdPartiesController#new`.
import { Head } from '@inertiajs/react'

import { ThirdPartyForm, type ThirdPartyFormProps } from '../../../components/finance/ThirdPartyForm'
import { PageHeader } from '../../../components/ui'

export default function New(props: ThirdPartyFormProps) {
  return (
    <>
      <Head title="Nouveau tiers" />
      <PageHeader dense crumbs={[{ label: 'Tiers', href: props.urls.index }, { label: 'Nouveau tiers' }]} title="Nouveau tiers" />
      <ThirdPartyForm {...props} />
    </>
  )
}
