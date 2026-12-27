// Un nouveau séjour, vide ou parti d'un autre. Rendu par `StaysController#new`.
import { Head } from '@inertiajs/react'

import { StayForm } from '../../components/stays/form/StayForm'
import type { StayFormProps } from '../../components/stays/form/types'
import { Notice, PageHeader } from '../../components/ui'

export default function New(props: StayFormProps) {
  const { copy, initial, urls } = props
  return (
    <>
      <Head title="Nouveau séjour" />
      <PageHeader crumbs={[{ label: 'Séjours', href: urls.index }, { label: 'Nouveau séjour' }]} title="Nouveau séjour" phrase="Un client et des dates suffisent, le reste peut venir plus tard." />
      {copy && (
        <Notice title={`Copie du séjour #${copy.id}${copy.name ? `, ${copy.name}` : ''}${copy.period ? ` (${copy.period})` : ''}`} tone={copy.missing.length > 0 ? 'todo' : 'info'}>
          <p>
            {copy.dated
              ? 'Toute la composition est recalée sur cette arrivée. Vérifie, puis crée le séjour.'
              : 'Choisis la date d’arrivée : hébergement, espaces, repas, camping et activités s’y recalent, avec la même durée.'}
          </p>
          {copy.missing.length > 0 && <p>Pas de créneau à la nouvelle date, à reprogrammer : {copy.missing.join(', ')}.</p>}
        </Notice>
      )}
      {/* Recalé sur une autre arrivée, le formulaire repart des nouvelles valeurs. */}
      <StayForm key={copy?.dated ? initial.arrivalDate : 'new'} {...props} />
    </>
  )
}
