// Une nouvelle fiche papier. Rendu par `Finance::PaperSheetsController#new`.
import { Head } from '@inertiajs/react'

import { PaperSheetForm, type PaperSheetFormProps } from '../../../components/accounts/PaperSheetForm'
import { PageHeader } from '../../../components/ui'

export default function New(props: PaperSheetFormProps) {
  return (
    <>
      <Head title="Nouvelle fiche papier" />
      <PageHeader crumbs={[{ label: 'Fiches papier', href: props.urls.index }, { label: 'Nouvelle fiche' }]} title="Nouvelle fiche papier" />
      <PaperSheetForm {...props} />
    </>
  )
}
