// Un nouvel article. Rendu par `Finance::CatalogController#new`.
import { Head } from '@inertiajs/react'

import { ItemForm, type ItemFormProps } from '../../../components/catalog/ItemForm'
import { PageHeader } from '../../../components/ui'

export default function New(props: ItemFormProps) {
  return (
    <>
      <Head title="Nouvel article" />
      <PageHeader crumbs={[{ label: 'Catalogue', href: props.urls.index }, { label: 'Nouvel article' }]} title="Nouvel article" />
      <ItemForm {...props} />
    </>
  )
}
