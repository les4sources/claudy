// Un compte du plan. Rendu par `Finance::GeneralAccountsController#edit`.
import { Head } from '@inertiajs/react'

import { GeneralAccountForm, type GeneralAccountFormProps } from '../../../components/finance/GeneralAccountForm'
import { ActionButton, PageHeader } from '../../../components/ui'

export default function Edit({ title, ...props }: GeneralAccountFormProps & { title: string }) {
  return (
    <>
      <Head title={`Compte ${title}`} />
      <PageHeader
        dense
        crumbs={[{ label: 'Plan comptable', href: props.urls.index }, { label: title }]}
        title={`Compte ${title}`}
        actions={
          props.urls.account && (
            <ActionButton
              variant="ghost"
              icon="trash"
              method="delete"
              href={props.urls.account}
              confirm={{ title: `Supprimer le compte ${title} ?`, text: 'Un compte qui porte des écritures ne se supprime pas : désactive-le.', confirmLabel: 'Supprimer', danger: true }}
            >
              Supprimer
            </ActionButton>
          )
        }
      />
      <GeneralAccountForm {...props} />
    </>
  )
}
