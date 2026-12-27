// ESPÈCES : le catalogue, avec le calendrier de récolte par défaut de chacune.
// Une espèce naît depuis la fiche d'une plante ; ici, on la complète.
// Rendu par `PlantSpeciesController#index` (`Maps::SpeciesProps#list`).
import { Head } from '@inertiajs/react'

import { MiniHarvest } from '../../components/map/Harvest'
import type { HarvestWindow } from '../../components/map/types'
import { Badge, Empty, FilterBar, PageHeader, SearchFilter, Table, type SelectOption } from '../../components/ui'

export type SpeciesRow = {
  id: number
  name: string
  latinName: string | null
  family: string | null
  url: string
  windows: HarvestWindow[]
  plants: number
  toPlace: number
}

export type Props = { query: string; parts: SelectOption[]; species: SpeciesRow[] }

export default function Index({ query, parts, species }: Props) {
  const count = `${species.length} ${query ? 'résultat' : 'espèce'}${species.length > 1 ? 's' : ''}`
  return (
    <>
      <Head title="Espèces" />
      <PageHeader title="Espèces" phrase={`${count}.`} intro="Une plante sans calendrier de récolte à elle suit celui de son espèce." />
      <div className="ui-stack">
        <FilterBar>
          <SearchFilter value={query} label="Chercher une espèce" placeholder="Nom ou nom latin…" />
        </FilterBar>
        <section className="ui-card ui-list-card" aria-label="Les espèces">
          <Table
            caption="Les espèces"
            rows={species}
            rowKey={({ id }) => id}
            empty={
              <Empty title="Aucune espèce">
                {query ? `Rien ne correspond à « ${query} ».` : 'Une espèce se crée depuis la fiche d’une plante, sur la carte.'}
              </Empty>
            }
            columns={[
              {
                key: 'name',
                label: 'Espèce',
                render: ({ name, latinName, url }) => (
                  <>
                    <a className="ui-row-t" href={url}>
                      {name}
                    </a>
                    {latinName && <i className="ui-mp-latin">{latinName}</i>}
                  </>
                ),
              },
              { key: 'family', label: 'Famille', mobile: 'bare', render: ({ family }) => family },
              {
                key: 'harvest',
                label: 'Récolte',
                mobile: 'hide',
                render: ({ windows }) => (windows.length > 0 ? <MiniHarvest windows={windows} parts={parts} /> : <span className="ui-muted">Pas de calendrier</span>),
              },
              { key: 'toPlace', label: 'À placer', mobile: 'bare', render: ({ toPlace }) => toPlace > 0 && <Badge tone="yellow">{toPlace} à placer</Badge> },
              { key: 'plants', label: 'Plantes', align: 'right', mobile: 'aside', render: ({ plants }) => plants },
            ]}
          />
        </section>
      </div>
    </>
  )
}
