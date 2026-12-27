// Modifier un tiers. Rendu par `Finance::ThirdPartiesController#edit`.
import { Head } from '@inertiajs/react'

import { ThirdPartyForm, type ThirdPartyFormProps } from '../../../components/finance/ThirdPartyForm'
import { PageHeader } from '../../../components/ui'

export default function Edit({ title, ...props }: ThirdPartyFormProps & { title: string }) {
  return (
    <>
      <Head title={`Modifier ${title}`} />
      <PageHeader dense crumbs={[{ label: 'Tiers', href: props.urls.index }, { label: title }]} title={title} />
      <ThirdPartyForm {...props} />
    </>
  )
}
