// Modifier une session de batch cooking. Rendu par
// `Finance::BatchCookingSessionsController#edit`.
import { Head } from '@inertiajs/react'

import { BatchCookingForm, type BatchCookingFormProps } from '../../../components/accounts/BatchCookingForm'
import { PageHeader } from '../../../components/ui'

export default function Edit({ title, ...props }: BatchCookingFormProps & { title: string }) {
  return (
    <>
      <Head title={title} />
      <PageHeader crumbs={[{ label: 'Batch cooking', href: props.urls.index }, { label: title }]} title={title} />
      <BatchCookingForm {...props} />
    </>
  )
}
