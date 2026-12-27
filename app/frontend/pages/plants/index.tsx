// PLANTES : l'inventaire du domaine. Une plante s'ouvre sur la carte.
// Rendu par `PlantsController#index` (`Maps::PlantListProps`).
import { Head } from '@inertiajs/react'

import { PlantThumb } from '../../components/map/PlantThumb'
import type { PlantRef } from '../../components/map/types'
import {
  ActiveFilters,
  Badge,
  Button,
  Empty,
  FilterBar,
  PageHeader,
  SearchableSelect,
  SearchFilter,
  Stat,
  Stats,
  Status,
  Table,
  visitWithParam,
  type SelectOption,
} from '../../components/ui'
import type { StatusOf } from '../../components/stays/types'

export type PlantRow = PlantRef & { species: string | null; zone: string | null; status: string; healthStatus: StatusOf | null }

type FilterName = 'status' | 'health' | 'zone' | 'stratum'

export type Props = {
  plants: PlantRow[]
  counters: { key: string; label: string; value: number; href: string; current: boolean }[]
  total: number
  toPlace: number
  filters: Record<FilterName | 'q' | 'placed', string | null>
  filtered: boolean
  choices: Record<FilterName, SelectOption[]>
  canEdit: boolean
  urls: { clear: string; new: string }
}

const FILTERS: { name: FilterName; label: string; all: string }[] = [
  { name: 'zone', label: 'Zone', all: 'Toutes les zones' },
  { name: 'stratum', label: 'Strate', all: 'Toutes les strates' },
  { name: 'health', label: 'Santé', all: 'Toute santé' },
  { name: 'status', label: 'Statut', all: 'Tous les statuts' },
]

const plural = (count: number) => `${count} plante${count > 1 ? 's' : ''}`

export default function Index({ plants, counters, total, toPlace, filters, filtered, choices, canEdit, urls }: Props) {
  return (
    <>
      <Head title="Plantes" />
      <PageHeader
        title="Plantes"
        phrase={toPlace > 0 ? `${plural(total)}, dont ${toPlace} à placer sur la carte.` : `${plural(total)} au domaine.`}
        actions={
          canEdit && (
            <Button variant="primary" icon="plus" href={urls.new}>
              Nouvelle plante
            </Button>
          )
        }
      />
      <div className="ui-stack">
        <Stats label="Les plantes du domaine">
          {counters.map(({ key, ...counter }) => (
            <Stat key={key} {...counter} />
          ))}
        </Stats>
        <FilterBar>
          <SearchFilter value={filters.q ?? ''} label="Chercher une plante" placeholder="Nom, espèce, numéro…" />
          {FILTERS.map(({ name, label, all }) => (
            <div className="ui-mp-pick" key={name}>
              <SearchableSelect label={label} hideLabel placeholder={all} clearable options={choices[name]} value={filters[name]} onChange={(value) => visitWithParam(name, value)} />
            </div>
          ))}
        </FilterBar>
        {filtered && <ActiveFilters filters={activeFilters(filters, choices)} clearHref={urls.clear} count={plural(plants.length)} />}
        <section className="ui-card ui-list-card" aria-label="Les plantes">
          <Table
            caption="Les plantes"
            rows={plants}
            rowKey={(plant) => plant.id}
            rowClass={(plant) => (plant.dead ? 'ui-mp-dead' : undefined)}
            empty={<Empty title="Aucune plante">Aucune plante ne correspond à ces filtres.</Empty>}
            columns={[
              {
                key: 'name',
                label: 'Plante',
                render: (plant) => (
                  <span className="ui-mp-plant">
                    <PlantThumb plant={plant} />
                    <span>
                      <a className="ui-row-t" href={plant.url}>
                        {plant.name}
                      </a>
                      {plant.species && plant.species !== plant.name && <small>{plant.species}</small>}
                    </span>
                  </span>
                ),
              },
              { key: 'number', label: 'N°', align: 'right', mobile: 'aside', render: ({ number }) => number },
              { key: 'zone', label: 'Zone', mobile: 'bare', render: ({ zone }) => zone },
              { key: 'status', label: 'Statut', mobile: 'bare', render: ({ status }) => status },
              { key: 'health', label: 'Santé', mobile: 'bare', render: ({ healthStatus }) => healthStatus && <Status {...healthStatus} /> },
              {
                key: 'placed',
                label: 'Sur la carte',
                mobile: 'bare',
                render: ({ placed, dead }) => (placed ? 'Placée' : !dead && <Badge tone="yellow">À placer</Badge>),
              },
            ]}
          />
        </section>
      </div>
    </>
  )
}

function activeFilters(filters: Props['filters'], choices: Props['choices']) {
  const label = (name: string, value: string) => {
    if (name === 'q') return `« ${value} »`
    if (name === 'placed') return value === 'yes' ? 'Sur la carte' : 'À placer'
    return choices[name as FilterName].find((choice) => choice.value === value)?.label ?? value
  }
  const active = Object.entries(filters).filter((entry): entry is [string, string] => Boolean(entry[1]))
  return active.map(([name, value]) => {
    const rest = new URLSearchParams(active.filter(([other]) => other !== name))
    return { label: label(name, value), removeHref: `?${rest}` }
  })
}
