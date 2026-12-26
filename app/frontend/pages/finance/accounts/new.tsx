// Ouvrir un compte courant. Rendu par `Finance::AccountsController#new`.
import { Head } from '@inertiajs/react'

import { AccountForm, type AccountFormProps } from '../../../components/accounts/AccountForm'
import { PageHeader } from '../../../components/ui'

export default function New(props: AccountFormProps) {
  return (
    <>
      <Head title="Nouveau compte" />
      <PageHeader crumbs={[{ label: 'Comptes courants', href: props.urls.index }, { label: 'Nouveau compte' }]} title="Nouveau compte" />
      <AccountForm {...props} />
    </>
  )
}
