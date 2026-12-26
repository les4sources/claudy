// Ajouter une activité. Rendu par `ExperiencesController#new`.
import { Head } from '@inertiajs/react'

import { ExperienceForm, type ExperienceFormData } from '../../components/experiences/ExperienceForm'
import { PageHeader } from '../../components/ui'

export default function New(props: ExperienceFormData) {
  return (
    <>
      <Head title="Nouvelle activité" />
      <PageHeader crumbs={[{ label: 'Activités', href: props.urls.index }, { label: 'Nouvelle activité' }]} title="Nouvelle activité" phrase="Tu poseras ses créneaux ensuite, depuis sa fiche." />
      <ExperienceForm {...props} />
    </>
  )
}
