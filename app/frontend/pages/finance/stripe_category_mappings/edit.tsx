// Où va une catégorie de ventes Stripe. Rendu par
// `Finance::StripeCategoryMappingsController#edit`.
import { Head } from '@inertiajs/react'

import { StripeMappingForm, type StripeMappingFormProps } from '../../../components/finance/StripeMappingForm'
import { PageHeader } from '../../../components/ui'

export default function Edit({ title, ...props }: StripeMappingFormProps & { title: string }) {
  return (
    <>
      <Head title={`Correspondance : ${title}`} />
      <PageHeader dense crumbs={[{ label: 'Stripe', href: props.urls.index }, { label: title }]} title={`Correspondance : ${title}`} />
      <StripeMappingForm {...props} />
    </>
  )
}
