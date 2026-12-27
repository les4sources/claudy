// BIODIVERSITÉ : les plantes, animaux et champignons relevés au domaine.
// Rendu par `MapObservationsController#page` (`Maps::ObservationsProps`).
import { Head } from '@inertiajs/react'

import { RealmIcon } from '../../components/map/RealmIcon'
import { Badge, Button, Empty, FilterBar, PageHeader, SearchableSelect, Segmented, Table, visitWithParam, type Segment, type SelectOption } from '../../components/ui'

export type Observation = {
  id: number
  url: string
  realm: string
  realmLabel: string
  species: string
  latinName: string | null
  count: number | null
  date: string | null
  observer: string | null
  imported: boolean
}

export type Props = {
  observations: Observation[]
  speciesCount: number
  total: number
  realms: Segment[]
  species: string | null
  year: string | null
  filtered: boolean
  choices: { species: SelectOption[]; years: SelectOption[] }
  urls: { clear: string; map: string }
}

export default function Page({ observations, speciesCount, total, realms, species, year, filtered, choices, urls }: Props) {
  const phrase = `${speciesCount} espèce${speciesCount > 1 ? 's' : ''} en ${total} relevé${total > 1 ? 's' : ''}${filtered ? ', avec ces filtres' : ''}.`
  return (
    <>
      <Head title="Biodiversité" />
      <PageHeader
        title="Biodiversité"
        phrase={phrase}
        intro="Pour ajouter un relevé : sur la carte, couche Biodiversité, touche l’endroit."
        actions={
          <Button icon="map" href={urls.map}>
            Ouvrir la carte
          </Button>
        }
      />
      <div className="ui-stack">
        <FilterBar>
          <Segmented label="Règne" items={realms} />
          <div className="ui-mp-pick">
            <SearchableSelect label="Espèce" hideLabel placeholder="Toutes les espèces" clearable options={choices.species} value={species} onChange={(value) => visitWithParam('species', value)} />
          </div>
          <div className="ui-mp-pick">
            <SearchableSelect label="Année" hideLabel placeholder="Toutes les années" clearable options={choices.years} value={year} onChange={(value) => visitWithParam('year', value)} />
          </div>
          {filtered && (
            <Button variant="ghost" href={urls.clear}>
              Tout effacer
            </Button>
          )}
        </FilterBar>
        <section className="ui-card ui-list-card" aria-label="Les relevés">
          <Table
            caption="Les relevés"
            rows={observations}
            rowKey={({ id }) => id}
            empty={<Empty title="Aucun relevé">{filtered ? 'Rien ne correspond à ces filtres.' : 'Le premier se fait sur la carte.'}</Empty>}
            columns={[
              {
                key: 'species',
                label: 'Espèce',
                render: ({ url, realm, realmLabel, species: name, latinName }) => (
                  <span className="ui-mp-plant">
                    <RealmIcon realm={realm} label={realmLabel} />
                    <span>
                      <a className="ui-row-t" href={url}>
                        {name}
                      </a>
                      {latinName && <i className="ui-mp-latin">{latinName}</i>}
                    </span>
                  </span>
                ),
              },
              { key: 'count', label: 'Nombre', align: 'right', render: ({ count }) => count },
              { key: 'date', label: 'Date', mobile: 'bare', render: ({ date }) => date },
              { key: 'observer', label: 'Vu par', render: ({ observer }) => observer },
              { key: 'source', label: 'Source', hideLabel: true, mobile: 'bare', render: ({ imported }) => imported && <Badge>observations.be</Badge> },
            ]}
          />
        </section>
      </div>
    </>
  )
}
