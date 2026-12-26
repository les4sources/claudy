// Modifier : charges fixes. Rendu par `Finance::RecurringExpensesController#edit`.
import { Head } from '@inertiajs/react'

import { RecurringExpenseForm, type RecurringExpenseFormProps } from '../../../components/finance/RecurringExpenseForm'
import { ActionButton, PageHeader } from '../../../components/ui'

export type Props = Omit<RecurringExpenseFormProps, 'urls'> & { title: string; urls: RecurringExpenseFormProps['urls'] & { update: string } }

export default function Edit({ title, ...props }: Props) {
  return (
    <>
      <Head title={`Modifier ${title}`} />
      <PageHeader
        dense
        crumbs={[{ label: 'Charges fixes', href: props.urls.index }, { label: title }]}
        title={title}
        actions={
          <ActionButton
            variant="ghost"
            icon="trash"
            href={props.urls.update}
            method="delete"
            confirm={{ title: `Supprimer « ${title} » ?`, text: 'La trésorerie ne la projettera plus. Si le contrat se termine, indique plutôt sa date de fin.', confirmLabel: 'Supprimer', danger: true }}
          >
            Supprimer
          </ActionButton>
        }
      />
      <RecurringExpenseForm {...props} />
    </>
  )
}
