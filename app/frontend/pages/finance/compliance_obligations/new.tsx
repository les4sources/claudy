// Nouvelle obligation. Rendu par `Finance::ComplianceObligationsController#new`.
import { Head } from '@inertiajs/react'

import { ObligationForm, type ObligationFormProps } from '../../../components/finance/ObligationForm'
import { PageHeader } from '../../../components/ui'

export default function New(props: ObligationFormProps) {
  return (
    <>
      <Head title="Nouvelle obligation" />
      <PageHeader dense crumbs={[{ label: 'Obligations', href: props.urls.index }, { label: 'Nouvelle obligation' }]} title="Nouvelle obligation" />
      <ObligationForm {...props} />
    </>
  )
}
