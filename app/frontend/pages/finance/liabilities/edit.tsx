// Modifier : dettes et litiges. Rendu par `Finance::LiabilitiesController#edit`.
import { Head } from '@inertiajs/react'

import { LiabilityForm, type LiabilityFormProps } from '../../../components/finance/LiabilityForm'
import { ActionButton, PageHeader } from '../../../components/ui'

export type Props = Omit<LiabilityFormProps, 'urls'> & { title: string; urls: LiabilityFormProps['urls'] & { update: string } }

export default function Edit({ title, ...props }: Props) {
  return (
    <>
      <Head title={`Modifier ${title}`} />
      <PageHeader
        dense
        crumbs={[{ label: 'Dettes et litiges', href: props.urls.index }, { label: title }]}
        title={title}
        actions={
          <ActionButton
            variant="ghost"
            icon="trash"
            href={props.urls.update}
            method="delete"
            confirm={{ title: `Supprimer « ${title} » ?`, text: 'Seulement pour une erreur d’encodage. Une dette payée ou un litige gagné se solde ou s’abandonne par son statut, pour en garder la trace.', confirmLabel: 'Supprimer', danger: true }}
          >
            Supprimer
          </ActionButton>
        }
      />
      <LiabilityForm {...props} />
    </>
  )
}
