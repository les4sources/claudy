// Modifier une fiche papier. Rendu par `Finance::PaperSheetsController#edit`.
import { Head } from '@inertiajs/react'

import { PaperSheetForm, type PaperSheetFormProps } from '../../../components/accounts/PaperSheetForm'
import { ActionButton, PageHeader } from '../../../components/ui'

export type Props = Omit<PaperSheetFormProps, 'urls'> & { title: string; urls: { index: string; encode: string; update: string } }

export default function Edit({ title, ...props }: Props) {
  const { urls } = props
  return (
    <>
      <Head title={`Modifier ${title}`} />
      <PageHeader
        crumbs={[{ label: 'Fiches papier', href: urls.index }, { label: title, href: urls.encode }, { label: 'Modifier' }]}
        title={title}
        actions={
          <ActionButton
            variant="ghost"
            icon="trash"
            href={urls.update}
            method="delete"
            confirm={{ title: 'Supprimer cette fiche ?', text: 'Ses écritures restent sur les comptes, détachées de la fiche.', confirmLabel: 'Supprimer', danger: true }}
          >
            Supprimer
          </ActionButton>
        }
      />
      <PaperSheetForm {...props} />
    </>
  )
}
