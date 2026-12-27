// Modifier un séjour. Rendu par `StaysController#edit`.
import { Head } from '@inertiajs/react'

import { StayForm } from '../../components/stays/form/StayForm'
import type { StayFormProps } from '../../components/stays/form/types'
import { ActionButton, Button, PageHeader } from '../../components/ui'

export default function Edit(props: StayFormProps & { stay: NonNullable<StayFormProps['stay']> }) {
  const { stay, urls, returnTo } = props
  return (
    <>
      <Head title={`Modifier le séjour, ${stay.name}`} />
      <PageHeader
        crumbs={[{ label: 'Séjours', href: urls.index }, { label: stay.name, href: stay.url }, { label: 'Modifier' }]}
        title={stay.name}
        actions={
          <>
            <Button icon="copy" href={stay.duplicateUrl}>
              Dupliquer
            </Button>
            <ActionButton
              variant="ghost"
              icon="trash"
              href={stay.url}
              method="delete"
              data={returnTo ? { return_to: returnTo } : {}}
              confirm={{ title: 'Supprimer ce séjour ?', text: 'Il quitte l’agenda et les listes. Ses paiements sont gardés.', confirmLabel: 'Supprimer le séjour', danger: true }}
            >
              Supprimer
            </ActionButton>
          </>
        }
      />
      <StayForm {...props} />
    </>
  )
}
