// Nouveau compte. Rendu par `Finance::GeneralAccountsController#new`.
import { Head } from '@inertiajs/react'

import { GeneralAccountForm, type GeneralAccountFormProps } from '../../../components/finance/GeneralAccountForm'
import { PageHeader } from '../../../components/ui'

export default function New(props: GeneralAccountFormProps) {
  return (
    <>
      <Head title="Nouveau compte" />
      <PageHeader dense crumbs={[{ label: 'Plan comptable', href: props.urls.index }, { label: 'Nouveau compte' }]} title="Nouveau compte" />
      <GeneralAccountForm {...props} />
    </>
  )
}
