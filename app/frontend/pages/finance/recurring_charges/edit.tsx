// Modifier une charge récurrente. Rendu par `Finance::RecurringChargesController#edit`.
import { Head } from '@inertiajs/react'

import { RecurringChargeForm, type RecurringChargeFormProps } from '../../../components/accounts/RecurringChargeForm'
import { ActionButton, PageHeader } from '../../../components/ui'

export type Props = Omit<RecurringChargeFormProps, 'urls'> & { title: string; urls: { index: string; update: string } }

export default function Edit({ title, ...props }: Props) {
  const { urls } = props
  return (
    <>
      <Head title={`Modifier ${title}`} />
      <PageHeader
        crumbs={[{ label: 'Charges récurrentes', href: urls.index }, { label: title }]}
        title={title}
        actions={
          <ActionButton
            variant="ghost"
            icon="trash"
            href={urls.update}
            method="delete"
            confirm={{ title: `Retirer « ${title} » ?`, text: 'Les écritures déjà générées restent sur les comptes.', confirmLabel: 'Retirer', danger: true }}
          >
            Retirer
          </ActionButton>
        }
      />
      <RecurringChargeForm {...props} />
    </>
  )
}
