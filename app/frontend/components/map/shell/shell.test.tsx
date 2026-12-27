import { act, fireEvent, render, screen, waitFor, within } from '@testing-library/react'
import { beforeEach, describe, expect, it, vi } from 'vitest'

import type { MapState } from '../../../utils/map_engine'
import { dayLabel, relativeDay } from './Bars'
import { MapShell } from './MapShell'
import { resultsLabel } from './Search'
import type { Props } from './types'

// Le moteur (Leaflet) ne tourne pas ici : un double retient les gestes et
// publie l'état qu'on lui dicte.
const engine = vi.hoisted(() => ({
  calls: [] as unknown[][],
  publish: (_patch: object) => {},
}))

vi.mock('../../../utils/map_engine', () => {
  const initialState = (options: { date: string; unplaced: number }) => ({
    activeLayerId: '1', activeKind: 'network', panelOpen: true, sheet: null, sheetOpen: false, pendingGeometry: null,
    revisions: { observations: 0, bioindicators: 0, venues: 0, unplaced: 0 }, editable: true, tool: null, notice: null,
    locating: false, relief: false, geoportail: [], monthFocus: false, hideResolved: false, date: options.date, unplaced: options.unplaced,
    placement: { open: false, banner: false, selectedId: null, name: null, mode: null, hint: '', warn: false, confirm: null, last: null },
    search: { query: '', filters: {}, supported: true, active: false, pending: false, count: 0, index: -1 },
    measure: { active: false, shown: false },
    sketches: { list: [], shown: [], activeId: null, tool: 'hand', canUndo: false, status: 'saved' },
  })
  const spy = (name: string) => (...args: unknown[]) => {
    engine.calls.push([name, ...args])
  }
  class MapEngine {
    search = { setQuery: spy('setQuery'), setFilter: spy('setFilter'), step: spy('step'), clear: spy('clear'), keydown: spy('keydown') }
    sketches = { setVisible: spy('setVisible'), toggleActive: spy('toggleActive'), setTool: spy('setTool') }
    comments = { toggleResolved: spy('toggleResolved') }
    placement = { setList: spy('setList') }
    biodiversity = { setFilter: spy('setFilter:biodiversity') }
    pickPlant = spy('pickPlant')
    chooseLayer = spy('chooseLayer')
    toggleGeoportail = spy('toggleGeoportail')
    useTool = spy('useTool')
    setDate = spy('setDate')
    constructor(_root: unknown, _canvas: unknown, options: never, onChange: (state: object) => void) {
      let state: object = initialState(options)
      engine.publish = (patch) => {
        state = { ...state, ...patch }
        onChange(state)
      }
    }
    start() {}
    destroy() {}
  }
  return { initialState, MapEngine }
})

const LAYERS = [
  { id: '1', name: 'Eau', kind: 'network', network: 'water', color: '#2563EB' },
  { id: '2', name: 'Gestion', kind: 'management', network: null, color: null },
  { id: '3', name: 'Plantes nourricières', kind: 'plants', network: null, color: null },
  { id: '4', name: 'Hébergements et salles', kind: 'venues', network: null, color: null },
  { id: '5', name: 'Biodiversité', kind: 'biodiversity', network: null, color: null },
]

const props = {
  map: {
    date: '2026-12-27', today: '2026-12-27', readOnly: false, unplaced: 3, layers: LAYERS,
    urls: { venuesTodo: '/map/venues/todo', observations: '/map/observations', bioindicators: '/map/bioindicators', unplaced: '/map/plants/unplaced', uploads: '/uploads' },
    geoportail: [{ key: 'cadastre', name: 'Cadastre', group: 'rules' }, { key: 'pentes', name: 'Pentes', group: 'relief' }],
  },
  baseLayers: [{ name: 'Orthophoto 2023', capturedOn: '05/2023', href: '/map?base_layer_id=1', current: true }],
  hasRelief: false,
  geoportailGroups: [{ name: 'Milieux et règles', keys: ['cadastre'] }, { name: 'Relief, sol et eau', keys: ['pentes'] }],
  month: 'décembre',
  plantFilters: [{ name: 'health', label: 'Santé', options: [{ value: 'sick', label: 'Malade' }] }],
  legend: [{ label: 'Publique', color: '#2E7D4F' }],
  pages: [{ label: 'Carnet', href: '/map/carnet' }, { label: 'Terranova', href: 'https://exemple.test', external: true }],
} as unknown as Props

function open(options: object = {}) {
  render(<MapShell options={{ ...props.map!, ...options }} screen={props} />)
}

function publish(patch: Partial<MapState>) {
  act(() => engine.publish(patch))
}

// Rails répond à chaque liste par son adresse, sans les filtres.
const LISTS: Record<string, object> = {
  '/map/venues/todo': { names: ['La Chevêche'] },
  '/map/observations': {
    rows: [{ id: 23, realm: 'fauna', realmLabel: 'Faune', title: 'Salamandre tachetée', latinName: null, detail: '3 novembre 2026' }],
    ids: null, total: 1, speciesCount: 1, filtered: false, choices: { realm: [], species: [], year: [] },
  },
  '/map/plants/unplaced': {
    rows: [{ id: 5, name: 'Pommier Boskoop', number: '5', url: '/map', placed: false, dead: false, thumbUrl: null, stratum: 'tree', health: null, detail: 'Pommier' }],
    total: 3, zones: [{ value: 'Verger', label: 'Verger' }],
  },
}
const asked = vi.fn((url: string) => {
  const body = LISTS[url.split('?')[0]]
  return Promise.resolve(new Response(JSON.stringify(body), { headers: { 'Content-Type': 'application/vnd.claudy.sheet+json' } }))
})

describe('la carte', () => {
  beforeEach(() => {
    engine.calls.length = 0
    window.localStorage.clear()
    asked.mockClear()
    vi.stubGlobal('fetch', asked)
  })

  it('nomme la couche choisie, et en change d’un toucher', () => {
    open()
    expect(screen.getByRole('button', { name: 'Eau', pressed: true })).toBeTruthy()
    fireEvent.click(screen.getByRole('button', { name: 'Gestion' }))
    expect(engine.calls).toEqual([['chooseLayer', '2']])
    fireEvent.click(screen.getByRole('button', { name: 'Aucune, la carte seule' }))
    expect(engine.calls[1]).toEqual(['chooseLayer', null])
  })

  it('ne lit une liste qu’avec sa couche, et la relit quand la carte le dit', async () => {
    open()
    expect(asked).not.toHaveBeenCalled()
    publish({ activeLayerId: '4', activeKind: 'venues' })
    expect(await screen.findByText('La Chevêche')).toBeTruthy()
    publish({ activeLayerId: '5', activeKind: 'biodiversity' })
    expect(await screen.findByRole('button', { name: /Salamandre tachetée/ })).toBeTruthy()
    // Sans filtre, la carte montre tous les relevés.
    expect(engine.calls).toContainEqual(['setFilter:biodiversity', null])
    asked.mockClear()
    publish({ revisions: { observations: 1, bioindicators: 0, venues: 0, unplaced: 0 } })
    await waitFor(() => expect(asked.mock.calls.map(([url]) => url)).toEqual(['/map/observations']))
  })

  it('donne au moteur la liste du tiroir, et choisit une plante dedans', async () => {
    open()
    const placement = { open: true, banner: false, selectedId: null, name: null, mode: null, hint: '', warn: false, confirm: null, last: null }
    publish({ placement })
    const plant = await screen.findByRole('button', { name: /Pommier Boskoop/ })
    expect(screen.getByText('1 sur 3 à placer')).toBeTruthy()
    const [, rows, filters] = engine.calls.find(([name]) => name === 'setList') as [string, { id: number }[], object]
    expect(rows.map((row) => row.id)).toEqual([5])
    expect(filters).toEqual({ zone: null, total: 3 })
    fireEvent.click(plant)
    expect(engine.calls.at(-1)).toEqual(['pickPlant', { plantId: 5, plantName: 'Pommier Boskoop' }])
    publish({ placement: { ...placement, selectedId: 5 } })
    expect(screen.getByRole('button', { name: /Pommier Boskoop/, pressed: true })).toBeTruthy()
  })

  it('n’offre que les outils de la couche', () => {
    open()
    const tools = () => within(screen.getByRole('toolbar', { name: 'Dessiner sur la carte' })).getAllByRole('button').map((one) => one.title)
    expect(tools()).toEqual(['Nœud', 'Tracé', 'Déplacer, corriger un tracé', 'Supprimer'])
    publish({ activeLayerId: '4', activeKind: 'venues' })
    expect(tools()).toEqual(['Zone', 'Déplacer, corriger un tracé', 'Supprimer'])
    publish({ activeLayerId: '3', activeKind: 'plants', editable: false })
    expect(screen.queryByRole('toolbar')).toBeNull()
  })

  it('montre les gestes des plantes sous leur couche seulement, jamais en lecture seule', () => {
    open()
    expect(screen.queryByRole('button', { name: 'Nouvelle' })).toBeNull()
    publish({ activeLayerId: '3', activeKind: 'plants' })
    expect(screen.getAllByRole('button', { name: /Nouvelle/ }).length).toBeGreaterThan(0)
  })

  it('en lecture seule, ne propose ni plante à placer ni dessin', () => {
    open({ readOnly: true })
    publish({ activeLayerId: '3', activeKind: 'plants', editable: false })
    expect(screen.queryByRole('button', { name: /À placer/ })).toBeNull()
    expect(screen.queryByRole('button', { name: 'Nouveau dessin' })).toBeNull()
  })

  it('compte ce qui est affiché, et retient l’onglet', () => {
    open()
    fireEvent.click(screen.getByRole('tab', { name: 'Afficher' }))
    fireEvent.click(screen.getByLabelText('Cadastre'))
    expect(engine.calls).toEqual([['toggleGeoportail', 'cadastre', true]])
    publish({ geoportail: ['cadastre'], monthFocus: true })
    expect(screen.getByRole('tab', { name: /^Afficher\s?2$/ })).toBeTruthy()
    expect(screen.getByText('1 / 1')).toBeTruthy()
    expect(window.localStorage.getItem('claudy.map.panel.tab')).toBe('see')
  })

  it('cherche dans la couche, et parcourt les résultats', () => {
    open()
    fireEvent.change(screen.getByLabelText('Chercher dans la couche choisie'), { target: { value: 'vanne' } })
    expect(engine.calls).toEqual([['setQuery', 'vanne']])
    publish({ search: { query: 'vanne', filters: {}, supported: true, active: true, pending: false, count: 12, index: 2 } })
    expect(screen.getByText('3 / 12')).toBeTruthy()
    fireEvent.click(screen.getByRole('button', { name: 'Résultat suivant' }))
    expect(engine.calls[1]).toEqual(['step', 1])
  })

  it('ouvre le jour choisi, et ramène à aujourd’hui', () => {
    open()
    publish({ activeLayerId: '4', activeKind: 'venues', date: '2026-12-29' })
    expect(screen.getByText('Mardi 29 décembre')).toBeTruthy()
    expect(screen.getByText('dans 2 jours')).toBeTruthy()
    fireEvent.click(screen.getByRole('button', { name: 'Aujourd’hui' }))
    expect(engine.calls).toEqual([['setDate', '2026-12-27']])
  })

  it('remplace les outils de dessin par ceux de la note manuscrite', () => {
    open()
    const sketch = { id: '9', name: 'Idée de mare', folder: 'Hiver', count: 4 }
    publish({ sketches: { list: [sketch], shown: ['9'], activeId: '9', tool: 'pen', canUndo: false, status: 'error' } })
    expect(screen.queryByRole('toolbar', { name: 'Dessiner sur la carte' })).toBeNull()
    expect(screen.getByRole('button', { name: 'Stylo', pressed: true })).toBeTruthy()
    expect(screen.getByRole('button', { name: 'Pas enregistré, réessayer' })).toBeTruthy()
    expect(screen.getByText('Hiver')).toBeTruthy()
  })
})

describe('les libellés', () => {
  it('dit le jour', () => {
    expect(['2026-12-27', '2026-12-28', '2026-12-26', '2026-12-20'].map((day) => relativeDay(day, '2026-12-27'))).toEqual([
      'aujourd’hui', 'demain', 'hier', 'il y a 7 jours',
    ])
    expect(dayLabel('2027-01-01')).toBe('Vendredi 1er janvier')
  })

  it('compte les résultats', () => {
    expect([resultsLabel(0, -1), resultsLabel(1, -1), resultsLabel(4, -1), resultsLabel(4, 0)]).toEqual([
      'Aucun résultat', '1 résultat', '4 résultats', '1 / 4',
    ])
  })
})
