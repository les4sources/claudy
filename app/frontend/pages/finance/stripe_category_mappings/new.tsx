// Nouvelle correspondance. Rendu par `Finance::StripeCategoryMappingsController#new`.
import { Head } from '@inertiajs/react'

import { StripeMappingForm, type StripeMappingFormProps } from '../../../components/finance/StripeMappingForm'
import { PageHeader } from '../../../components/ui'

export default function New(props: StripeMappingFormProps) {
  return (
    <>
      <Head title="Nouvelle correspondance" />
      <PageHeader dense crumbs={[{ label: 'Stripe', href: props.urls.index }, { label: 'Nouvelle correspondance' }]} title="Nouvelle correspondance" />
      <StripeMappingForm {...props} />
    </>
  )
}
