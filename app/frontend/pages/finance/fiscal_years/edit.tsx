// Modifier un exercice. Rendu par `Finance::FiscalYearsController#edit`.
import { Head } from '@inertiajs/react'

import { FiscalYearForm, type FiscalYearFormProps } from '../../../components/finance/FiscalYearForm'
import { PageHeader } from '../../../components/ui'

export default function Edit({ title, ...props }: FiscalYearFormProps & { title: string }) {
  return (
    <>
      <Head title={`Modifier : ${title}`} />
      <PageHeader dense crumbs={[{ label: 'Exercices', href: props.urls.index }, { label: title }]} title={title} />
      <FiscalYearForm {...props} />
    </>
  )
}
