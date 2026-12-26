// Modifier un article. Rendu par `Finance::CatalogController#edit`.
import { Head } from '@inertiajs/react'

import { ItemForm, type ItemFormProps } from '../../../components/catalog/ItemForm'
import { PageHeader } from '../../../components/ui'

export type Props = Omit<ItemFormProps, 'urls'> & { title: string; urls: { index: string; show: string } }

export default function Edit({ title, ...props }: Props) {
  const { urls } = props
  return (
    <>
      <Head title={`Modifier ${title}`} />
      <PageHeader crumbs={[{ label: 'Catalogue', href: urls.index }, { label: title, href: urls.show }, { label: 'Modifier' }]} title={title} />
      <ItemForm {...props} />
    </>
  )
}
