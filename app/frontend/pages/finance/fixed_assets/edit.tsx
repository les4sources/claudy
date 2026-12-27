// Modifier une immobilisation. Rendu par `Finance::FixedAssetsController#edit`.
import { Head } from '@inertiajs/react'

import { FixedAssetForm, type FixedAssetFormProps } from '../../../components/finance/FixedAssetForm'
import { ActionButton, PageHeader } from '../../../components/ui'

export default function Edit({ title, ...props }: FixedAssetFormProps & { title: string }) {
  return (
    <>
      <Head title={`Modifier : ${title}`} />
      <PageHeader
        dense
        crumbs={[{ label: 'Immobilisations', href: props.urls.index }, { label: title }]}
        title={title}
        actions={
          props.urls.destroy && (
            <ActionButton
              variant="ghost"
              icon="trash"
              href={props.urls.destroy}
              method="delete"
              confirm={{ title: `Retirer « ${title} » du registre ?`, text: 'Ce bien n’a encore aucune dotation.', confirmLabel: 'Retirer', danger: true }}
            >
              Retirer du registre
            </ActionButton>
          )
        }
      />
      <FixedAssetForm {...props} />
    </>
  )
}
