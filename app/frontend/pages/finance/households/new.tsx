// Créer un ménage. Rendu par `Finance::HouseholdsController#new`.
import { Head } from '@inertiajs/react'

import { HouseholdForm, type HouseholdFormProps } from '../../../components/accounts/HouseholdForm'
import { PageHeader } from '../../../components/ui'

export default function New(props: HouseholdFormProps) {
  const { urls } = props
  return (
    <>
      <Head title="Nouveau ménage" />
      <PageHeader crumbs={[{ label: 'Comptes courants', href: urls.accounts }, { label: 'Ménages', href: urls.index }, { label: 'Nouveau ménage' }]} title="Nouveau ménage" />
      <HouseholdForm {...props} />
    </>
  )
}
