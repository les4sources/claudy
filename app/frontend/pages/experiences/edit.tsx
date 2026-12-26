// Modifier une activité. Rendu par `ExperiencesController#edit`.
import { Head } from '@inertiajs/react'

import { ExperienceForm, type ExperienceFormData } from '../../components/experiences/ExperienceForm'
import { PageHeader } from '../../components/ui'

export default function Edit(props: ExperienceFormData) {
  const { name } = props.experience
  return (
    <>
      <Head title={`Modifier ${name}`} />
      <PageHeader crumbs={[{ label: 'Activités', href: props.urls.index }, { label: name, href: props.urls.back }, { label: 'Modifier' }]} title={name} />
      <ExperienceForm {...props} />
    </>
  )
}
