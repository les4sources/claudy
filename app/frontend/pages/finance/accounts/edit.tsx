// Modifier un compte courant. Rendu par `Finance::AccountsController#edit`.
import { Head } from '@inertiajs/react'

import { AccountForm, type AccountFormProps } from '../../../components/accounts/AccountForm'
import { ActionButton, PageHeader } from '../../../components/ui'

export type Props = Omit<AccountFormProps, 'urls'> & { title: string; urls: { index: string; show: string } }

export default function Edit({ title, ...props }: Props) {
  const { urls } = props
  return (
    <>
      <Head title={`Modifier ${title}`} />
      <PageHeader
        crumbs={[{ label: 'Comptes courants', href: urls.index }, { label: title, href: urls.show }, { label: 'Modifier' }]}
        title={title}
        actions={
          <ActionButton
            variant="ghost"
            icon="trash"
            href={urls.show}
            method="delete"
            confirm={{ title: `Supprimer le compte « ${title} » ?`, text: 'Ses écritures partent avec lui.', confirmLabel: 'Supprimer', danger: true }}
          >
            Supprimer
          </ActionButton>
        }
      />
      <AccountForm {...props} />
    </>
  )
}
