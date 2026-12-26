// Nouvelle charge fixe. Rendu par `Finance::RecurringExpensesController#new`.
import { Head } from '@inertiajs/react'

import { RecurringExpenseForm, type RecurringExpenseFormProps } from '../../../components/finance/RecurringExpenseForm'
import { PageHeader } from '../../../components/ui'

export default function New(props: RecurringExpenseFormProps) {
  return (
    <>
      <Head title="Nouvelle charge fixe" />
      <PageHeader dense crumbs={[{ label: 'Charges fixes', href: props.urls.index }, { label: 'Nouvelle charge fixe' }]} title="Nouvelle charge fixe" />
      <RecurringExpenseForm {...props} />
    </>
  )
}
