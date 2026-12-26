// Modifier : obligations. Rendu par `Finance::ComplianceObligationsController#edit`.
import { Head } from '@inertiajs/react'

import { ObligationForm, type ObligationFormProps } from '../../../components/finance/ObligationForm'
import { PageHeader } from '../../../components/ui'

export type Props = Omit<ObligationFormProps, 'urls'> & { title: string; urls: ObligationFormProps['urls'] & { update: string } }

export default function Edit({ title, ...props }: Props) {
  return (
    <>
      <Head title={`Modifier ${title}`} />
      <PageHeader
        dense
        crumbs={[{ label: 'Obligations', href: props.urls.index }, { label: title }]}
        title={title}
      />
      <ObligationForm {...props} />
    </>
  )
}
