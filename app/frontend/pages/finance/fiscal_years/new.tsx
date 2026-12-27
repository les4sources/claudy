// Nouvel exercice. Rendu par `Finance::FiscalYearsController#new`.
import { Head } from '@inertiajs/react'

import { FiscalYearForm, type FiscalYearFormProps } from '../../../components/finance/FiscalYearForm'
import { PageHeader } from '../../../components/ui'

export default function New(props: FiscalYearFormProps) {
  return (
    <>
      <Head title="Nouvel exercice" />
      <PageHeader dense crumbs={[{ label: 'Exercices', href: props.urls.index }, { label: 'Nouvel exercice' }]} title="Nouvel exercice" />
      <FiscalYearForm {...props} />
    </>
  )
}
