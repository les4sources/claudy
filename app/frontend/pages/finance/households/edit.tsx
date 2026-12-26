// Modifier un ménage. Rendu par `Finance::HouseholdsController#edit`.
import { Head } from '@inertiajs/react'

import { HouseholdForm, type HouseholdFormProps } from '../../../components/accounts/HouseholdForm'
import { ActionButton, PageHeader } from '../../../components/ui'

export type Props = Omit<HouseholdFormProps, 'urls'> & { title: string; urls: { index: string; accounts: string; show: string } }

export default function Edit({ title, ...props }: Props) {
  const { urls } = props
  return (
    <>
      <Head title={`Modifier ${title}`} />
      <PageHeader
        crumbs={[{ label: 'Ménages', href: urls.index }, { label: title, href: urls.show }, { label: 'Modifier' }]}
        title={title}
        actions={
          <ActionButton
            variant="ghost"
            icon="trash"
            href={urls.show}
            method="delete"
            confirm={{ title: `Supprimer le ménage « ${title} » ?`, confirmLabel: 'Supprimer', danger: true }}
          >
            Supprimer
          </ActionButton>
        }
      />
      <HouseholdForm {...props} />
    </>
  )
}
