// Nouvelle immobilisation. Rendu par `Finance::FixedAssetsController#new`.
import { Head } from '@inertiajs/react'

import { FixedAssetForm, type FixedAssetFormProps } from '../../../components/finance/FixedAssetForm'
import { PageHeader } from '../../../components/ui'

export default function New(props: FixedAssetFormProps) {
  return (
    <>
      <Head title="Nouvelle immobilisation" />
      <PageHeader dense crumbs={[{ label: 'Immobilisations', href: props.urls.index }, { label: 'Nouvelle immobilisation' }]} title="Nouvelle immobilisation" />
      <FixedAssetForm {...props} />
    </>
  )
}
