// Une nouvelle session de batch cooking. Rendu par
// `Finance::BatchCookingSessionsController#new`.
import { Head } from '@inertiajs/react'

import { BatchCookingForm, type BatchCookingFormProps } from '../../../components/accounts/BatchCookingForm'
import { PageHeader } from '../../../components/ui'

export default function New(props: BatchCookingFormProps) {
  return (
    <>
      <Head title="Nouvelle session" />
      <PageHeader crumbs={[{ label: 'Batch cooking', href: props.urls.index }, { label: 'Nouvelle session' }]} title="Nouvelle session" />
      <BatchCookingForm {...props} />
    </>
  )
}
