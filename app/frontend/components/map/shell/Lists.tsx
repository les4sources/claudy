// Les listes sous une couche du panneau. Rails les filtre ; la carte dit quand les relire (`revisions`).
import { useEffect, useState } from 'react'

import type { MapList } from '../../../utils/map_engine'
import { plural } from '../../../utils/plural'
import { Disclosure, Notice, SearchableSelect, Skeleton, type SelectOption } from '../../ui'
import { RealmIcon } from '../RealmIcon'
import { explain, request } from '../sheets/api'
import type { MapView } from './types'

function useList<T>(url: string, filters: Record<string, string>, revision: number, active: boolean) {
  const [list, setList] = useState<T | null>(null)
  const [error, setError] = useState<string | null>(null)
  const query = new URLSearchParams(Object.entries(filters).filter(([, value]) => value !== '')).toString()
  useEffect(() => {
    if (!active) return
    let stale = false
    request<T>(query ? `${url}?${query}` : url)
      .then(({ body }) => {
        if (stale) return
        setList(body)
        setError(null)
      })
      .catch((reason) => stale || setError(explain(reason)))
    return () => {
      stale = true
    }
  }, [url, query, revision, active])
  return { list, error }
}

function useFilters(names: string[]) {
  const [filters, setFilters] = useState<Record<string, string>>(() => Object.fromEntries(names.map((name) => [name, ''])))
  return { filters, set: (name: string) => (value: string) => setFilters((now) => ({ ...now, [name]: value })) }
}

function Filter({ label, all, options, value, onChange }: { label: string; all: string; options: SelectOption[]; value: string; onChange: (value: string) => void }) {
  return <SearchableSelect label={label} hideLabel options={options} value={value} onChange={onChange} placeholder={all} clearable />
}

const Failed = ({ error }: { error: string }) => <Notice tone="no">{error}</Notice>

// La carte ne montre que les relevés retenus par le filtre.
function useMapFilter(view: MapView, ids: number[] | null | undefined) {
  const { act } = view
  const key = ids === undefined ? undefined : JSON.stringify(ids)
  useEffect(() => {
    if (key !== undefined) act((map) => map.biodiversity.setFilter(JSON.parse(key) as number[] | null))
  }, [act, key])
}

const revisionOf = (view: MapView, list: MapList) => view.state.revisions[list]

type Observations = {
  rows: { id: number; realm: string; realmLabel: string; title: string; latinName: string | null; detail: string }[]
  ids: number[] | null
  total: number
  speciesCount: number
  filtered: boolean
  choices: { realm: SelectOption[]; species: SelectOption[]; year: SelectOption[] }
}

export function ObservationList({ view, active }: { view: MapView; active: boolean }) {
  const { filters, set } = useFilters(['realm', 'species', 'year'])
  const { list, error } = useList<Observations>(view.options.urls.observations, filters, revisionOf(view, 'observations'), active)
  const chosen = Object.values(filters).filter(Boolean).length
  useMapFilter(view, list?.ids)
  if (error) return <Failed error={error} />
  if (!list) return <Skeleton lines={3} />
  return (
    <>
      <Disclosure summary="Filtrer" count={chosen || undefined}>
        <div className="ui-ms-filters">
          <Filter label="Règne" all="Tous les règnes" options={list.choices.realm} value={filters.realm} onChange={set('realm')} />
          <Filter label="Année" all="Toutes les années" options={list.choices.year} value={filters.year} onChange={set('year')} />
          <Filter label="Espèce" all="Toutes les espèces" options={list.choices.species} value={filters.species} onChange={set('species')} />
        </div>
      </Disclosure>
      <p className="ui-ms-count">
        <b>{plural(list.speciesCount, 'espèce')}</b> · {plural(list.total, 'relevé')}
      </p>
      {list.rows.length === 0 && <p className="ui-hint">{list.filtered ? 'Aucun relevé pour ce filtre.' : 'Aucun relevé pour l’instant : touche la carte pour noter ce que tu vois.'}</p>}
      <ul className="ui-ms-rows">
        {list.rows.map((row) => (
          <li key={row.id}>
            <button type="button" onClick={() => view.act((map) => map.focusObservation(row.id))}>
              <RealmIcon realm={row.realm} label={row.realmLabel} />
              <span>
                <b>{row.title}</b>
                {row.latinName && <i>{row.latinName}</i>}
                <small>{row.detail}</small>
              </span>
            </button>
          </li>
        ))}
      </ul>
    </>
  )
}

// Les gîtes et salles sans tracé : rien tant qu'il n'y en a pas.
export function VenuesTodo({ view, active }: { view: MapView; active: boolean }) {
  const { list } = useList<{ names: string[] }>(view.options.urls.venuesTodo, {}, revisionOf(view, 'venues'), active)
  if (!list || list.names.length === 0) return null
  return (
    <div className="ui-ms-todo">
      <b>À tracer</b>
      <p>Dessine une zone sur la carte, puis relie-la à :</p>
      <ul>
        {list.names.map((name) => (
          <li key={name}>{name}</li>
        ))}
      </ul>
    </div>
  )
}
