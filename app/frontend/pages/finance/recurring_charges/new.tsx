// Une nouvelle charge récurrente. Rendu par `Finance::RecurringChargesController#new`.
import { Head } from '@inertiajs/react'

import { RecurringChargeForm, type RecurringChargeFormProps } from '../../../components/accounts/RecurringChargeForm'
import { PageHeader } from '../../../components/ui'

export default function New(props: RecurringChargeFormProps) {
  return (
    <>
      <Head title="Nouvelle charge" />
      <PageHeader crumbs={[{ label: 'Charges récurrentes', href: props.urls.index }, { label: 'Nouvelle charge' }]} title="Nouvelle charge" />
      <RecurringChargeForm {...props} />
    </>
  )
}
