// Les listes sous une couche du panneau, et celle du tiroir « Placer des
// plantes ». Rails les filtre ; la carte dit quand les relire (`revisions`).
import { useEffect, useRef, useState } from 'react'

import type { MapList } from '../../../utils/map_engine'
import { plural } from '../../../utils/plural'
import { Disclosure, Notice, SearchableSelect, Skeleton, TextField, type SelectOption } from '../../ui'
import { AgronomyIcon } from '../AgronomyIcon'
import { PlantThumb } from '../PlantThumb'
import { RealmIcon } from '../RealmIcon'
import { explain, request } from '../sheets/api'
import type { PlantRef } from '../types'
import type { MapView } from './types'

function useList<T>(url: string, filters: Record<string, string>, revision: number, active = true, delay = 0) {
  const [list, setList] = useState<T | null>(null)
  const [error, setError] = useState<string | null>(null)
  const query = new URLSearchParams(Object.entries(filters).filter(([, value]) => value !== '')).toString()
  useEffect(() => {
    if (!active) return
    let stale = false
    const wait = setTimeout(() => {
      request<T>(query ? `${url}?${query}` : url)
        .then(({ body }) => {
          if (stale) return
          setList(body)
          setError(null)
        })
        .catch((reason) => stale || setError(explain(reason)))
    }, delay)
    return () => {
      stale = true
      clearTimeout(wait)
    }
  }, [url, query, revision, active, delay])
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
function useMapFilter(view: MapView, name: 'biodiversity' | 'bioindicators', ids: number[] | null | undefined) {
  const { act } = view
  const key = ids === undefined ? undefined : JSON.stringify(ids)
  useEffect(() => {
    if (key !== undefined) act((map) => map[name].setFilter(JSON.parse(key) as number[] | null))
  }, [act, name, key])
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
  useMapFilter(view, 'biodiversity', list?.ids)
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

type Bioindicators = {
  rows: { id: number; agronomy: string | null; title: string; indicators: string | null; detail: string }[]
  ids: number[] | null
  total: number
  toAnalyze: number
  filtered: boolean
  choices: { status: SelectOption[]; indicator: SelectOption[] }
}

export function BioindicatorList({ view, active }: { view: MapView; active: boolean }) {
  const { filters, set } = useFilters(['status', 'indicator'])
  const { list, error } = useList<Bioindicators>(view.options.urls.bioindicators, filters, revisionOf(view, 'bioindicators'), active)
  const chosen = Object.values(filters).filter(Boolean).length
  useMapFilter(view, 'bioindicators', list?.ids)
  if (error) return <Failed error={error} />
  if (!list) return <Skeleton lines={3} />
  return (
    <>
      <Disclosure summary="Filtrer" count={chosen || undefined}>
        <div className="ui-ms-filters">
          <Filter label="Statut" all="Tous les relevés" options={list.choices.status} value={filters.status} onChange={set('status')} />
          <Filter label="Indicateur" all="Tous les indicateurs" options={list.choices.indicator} value={filters.indicator} onChange={set('indicator')} />
        </div>
      </Disclosure>
      <p className="ui-ms-count">
        <b>{plural(list.total, 'relevé')}</b>
        {list.toAnalyze > 0 && ` · ${list.toAnalyze} à analyser`}
      </p>
      {list.rows.length === 0 && (
        <p className="ui-hint">{list.filtered ? 'Aucun relevé pour ce filtre.' : 'Aucun relevé pour l’instant : touche la carte, ou « À ma position », et photographie les plantes.'}</p>
      )}
      <ul className="ui-ms-rows">
        {list.rows.map((row) => (
          <li key={row.id}>
            <button type="button" onClick={() => view.act((map) => map.focusBioindicator(row.id))}>
              <AgronomyIcon agronomy={row.agronomy} />
              <span>
                <b>{row.title}</b>
                {row.indicators && <span>{row.indicators}</span>}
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

type Unplaced = { rows: (PlantRef & { detail: string })[]; total: number; zones: SelectOption[] }

export function UnplacedList({ view }: { view: MapView }) {
  const { act, state } = view
  const { filters, set } = useFilters(['q', 'zone'])
  const { list, error } = useList<Unplaced>(view.options.urls.unplaced, filters, revisionOf(view, 'unplaced'), state.placement.open, 200)
  const { zone } = filters
  const latestZone = useRef(zone)
  latestZone.current = zone

  // Une fois une plante posée, le moteur choisit la suivante dans cette liste.
  useEffect(() => {
    if (list) act((map) => map.placement.setList(list.rows, { zone: latestZone.current || null, total: list.total }))
  }, [act, list])

  if (error) return <Failed error={error} />
  if (!list) return <Skeleton lines={5} />
  if (list.total === 0) return <p className="ui-ms-none">Toutes les plantes sont sur la carte.</p>
  return (
    <>
      <div className="ui-ms-filters">
        <TextField label="Rechercher une plante" hideLabel type="search" autoComplete="off" placeholder="Nom, espèce, numéro…" value={filters.q} onChange={(event) => set('q')(event.target.value)} />
        {list.zones.length > 0 && <Filter label="Zone" all="Toutes les zones" options={list.zones} value={zone} onChange={set('zone')} />}
      </div>
      <p className="ui-ms-count" role="status">
        {list.rows.length === 0 ? 'Aucune plante à placer ne correspond.' : list.rows.length === list.total ? `${list.total} à placer` : `${list.rows.length} sur ${list.total} à placer`}
      </p>
      <ul className="ui-ms-rows">
        {list.rows.map((plant) => (
          <li key={plant.id}>
            <button type="button" aria-pressed={state.placement.selectedId === plant.id} onClick={() => act((map) => map.pickPlant({ plantId: plant.id, plantName: plant.name }))}>
              <PlantThumb plant={plant} />
              <span>
                <b>{plant.name}</b>
                <small>{[plant.number && `#${plant.number.replace(/^#/, '')}`, plant.detail].filter(Boolean).join(' · ')}</small>
              </span>
            </button>
          </li>
        ))}
      </ul>
    </>
  )
}
