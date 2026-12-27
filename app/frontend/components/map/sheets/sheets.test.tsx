import { fireEvent, render, screen, waitFor, within } from '@testing-library/react'
import { beforeEach, describe, expect, it, vi } from 'vitest'

import type { MapEngine, MapOptions, MapState } from '../../../utils/map_engine'
import { railsKeys } from './api'
import { SheetHost } from './SheetHost'
import type { Answer, CommentProps, FeatureProps, PlantProps } from './types'

const reply = (body: object, status = 200) =>
  Promise.resolve(new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/vnd.claudy.sheet+json' } }))

const fetched = vi.fn<(url: string, init: RequestInit) => Promise<Response>>()
const engine = { onSheetEvent: vi.fn(), closePanel: vi.fn(), loadLayer: vi.fn(), movePlant: vi.fn(), openPanel: vi.fn() }
const act = (gesture: (map: MapEngine) => void) => gesture(engine as unknown as MapEngine)
const options = { urls: { uploads: '/uploads' } } as unknown as MapOptions

function view(url: string | null, nonce = 1, state: object = {}) {
  return <SheetHost options={options} act={act} state={{ sheet: url && { url, nonce }, pendingGeometry: null, ...state } as unknown as MapState} />
}

const sent = (index: number) => {
  const [url, init] = fetched.mock.calls[index]
  return { url, method: init.method, body: init.body ? JSON.parse(String(init.body)) : undefined }
}

const FEATURE = {
  kind: 'feature', id: 20, canEdit: true, url: '/map/features/20', title: 'La prairie du bas', photos: [], accept: 'image/jpeg', audit: ['Créé le 3 mai 2026'],
  layer: { id: '2', kind: 'management', network: null, label: 'Gestion', color: null },
  featureKind: 'zone', missingTranslations: [], venueKeys: [],
  values: {
    name: 'La prairie du bas', nameEn: '', nameNl: '', description: '', descriptionEn: '', descriptionNl: '', managementNotes: '', instructions: '',
    nodeType: '', waterSource: '', equipment: '', unifiDeviceId: '', gauge: 'main', access: 'public', icon: '',
  },
  choices: { nodeTypes: [], waterSources: [], nonPotable: [], equipments: [], gauges: [], access: [], icons: [], venues: [] },
  unifi: null, length: null, voiceNotes: null,
  tasks: { list: [], createUrl: '/map/features/20/map_tasks', notebookUrl: '/map/carnet', sector: 'terrain', sectors: [{ value: 'terrain', label: 'Terrain' }], empty: 'Aucune tâche.' },
} satisfies FeatureProps

const open = async (sheet: object, url = '/map/features/20') => {
  fetched.mockReturnValueOnce(reply({ sheet }))
  const screenView = render(view(url))
  await screen.findByRole('heading', { level: 2, name: (sheet as { title: string }).title })
  return screenView
}

describe('les fiches de la carte', () => {
  beforeEach(() => {
    fetched.mockReset()
    Object.values(engine).forEach((spy) => spy.mockReset())
    vi.stubGlobal('fetch', fetched)
  })

  it('n’envoie que les champs de la couche, et dit à la carte ce qui change', async () => {
    await open(FEATURE)
    fireEvent.change(screen.getByLabelText('Nom'), { target: { value: 'Le verger' } })
    const event = { type: 'saved', id: 20, layerId: '2' }
    fetched.mockReturnValueOnce(reply({ sheet: { ...FEATURE, title: 'Le verger', values: { ...FEATURE.values, name: 'Le verger' } }, event, notice: 'Enregistré.' }))
    fireEvent.click(screen.getByRole('button', { name: 'Enregistrer' }))
    expect(await screen.findByText('Enregistré.')).toBeTruthy()
    expect(sent(1)).toEqual({ url: '/map/features/20', method: 'PATCH', body: { map_feature: { name: 'Le verger', description: '', management_notes: '', photos: [] } } })
    expect(engine.onSheetEvent).toHaveBeenCalledWith(event)
  })

  it('crée un objet avec le tracé qu’on vient de finir', async () => {
    fetched.mockReturnValueOnce(reply({ sheet: { ...FEATURE, id: null, url: '/map/features', title: 'Nouvel objet', tasks: null } }))
    const geometry = { type: 'Point', coordinates: [4.9, 50.3] }
    render(view('/map/features/new', 1, { pendingGeometry: geometry }))
    await screen.findByRole('heading', { level: 2 })
    fetched.mockReturnValueOnce(reply({ errors: ['La géométrie est illisible'] }, 422))
    fireEvent.click(screen.getByRole('button', { name: 'Enregistrer' }))
    expect((await screen.findByRole('alert')).textContent).toContain('La géométrie est illisible')
    const { method, body } = sent(1)
    expect(method).toBe('POST')
    expect(body.map_feature).toMatchObject({ map_layer_id: '2', feature_kind: 'zone', geometry: JSON.stringify(geometry) })
  })

  it('garde la saisie en cours quand on ajoute une tâche', async () => {
    await open(FEATURE)
    fireEvent.change(screen.getByLabelText('Nom'), { target: { value: 'Pas encore enregistré' } })
    fireEvent.click(screen.getByRole('button', { name: 'Ajouter une tâche' }))
    fireEvent.change(screen.getByLabelText('Tâche'), { target: { value: 'Fauche' } })
    fireEvent.click(screen.getByRole('checkbox', { name: 'juin' }))
    const task = { id: 1, url: '/map/tasks/1', label: 'Fauche', sector: 'terrain', sectorLabel: 'Terrain', frequency: '', notes: '', months: [6] }
    fetched.mockReturnValueOnce(reply({ sheet: { ...FEATURE, tasks: { ...FEATURE.tasks, list: [task] } } }, 201))
    fireEvent.click(screen.getByRole('button', { name: 'Ajouter la tâche' }))
    expect(await screen.findByRole('button', { name: 'Modifier la tâche Fauche' })).toBeTruthy()
    expect(sent(1).body).toEqual({ map_task: { label: 'Fauche', months: [6], frequency: '', sector: 'terrain', notes: '' } })
    expect((screen.getByLabelText('Nom') as HTMLInputElement).value).toBe('Pas encore enregistré')
  })

  it('en lecture seule, ne propose aucun geste', async () => {
    await open({ ...FEATURE, canEdit: false })
    expect(screen.queryByRole('button', { name: 'Enregistrer' })).toBeNull()
    expect(screen.queryByRole('button', { name: /Supprimer/ })).toBeNull()
    expect(screen.queryByRole('button', { name: 'Ajouter une tâche' })).toBeNull()
    expect(screen.getByLabelText('Nom').matches(':disabled')).toBe(true)
  })

  it('dit une coupure et une fiche disparue, avec de quoi réessayer', async () => {
    fetched.mockReturnValueOnce(Promise.resolve(new Response('', { status: 404, headers: { 'Content-Type': 'text/html' } })))
    render(view('/map/features/9'))
    expect((await screen.findByRole('alert')).textContent).toContain('n’est plus sur la carte')
    fetched.mockReturnValueOnce(reply({ sheet: FEATURE }))
    fireEvent.click(screen.getByRole('button', { name: 'Réessayer' }))
    expect(await screen.findByRole('heading', { level: 2, name: 'La prairie du bas' })).toBeTruthy()
  })

  it('ne remplace pas la fiche ouverte entre-temps, mais recharge la couche', async () => {
    const { rerender } = await open(FEATURE)
    let answer: (response: Response) => void = () => {}
    fetched.mockReturnValueOnce(new Promise((resolve) => (answer = resolve)))
    fireEvent.click(screen.getByRole('button', { name: 'Enregistrer' }))
    await waitFor(() => expect(fetched).toHaveBeenCalledTimes(2))
    fetched.mockReturnValueOnce(reply({ sheet: { ...FEATURE, id: 21, title: 'La haie nord' } }))
    rerender(view('/map/features/21', 2))
    await screen.findByRole('heading', { level: 2, name: 'La haie nord' })
    const late: Answer = { sheet: FEATURE, event: { type: 'saved', id: 20, layerId: '2' } }
    answer(await reply(late))
    await waitFor(() => expect(engine.loadLayer).toHaveBeenCalledWith('2'))
    expect(engine.onSheetEvent).not.toHaveBeenCalled()
    expect(screen.getByRole('heading', { level: 2, name: 'La haie nord' })).toBeTruthy()
  })

  it('résout un fil et ne laisse supprimer que ses messages', async () => {
    const person = { name: 'Lou', initials: 'L', tone: 1, photoUrl: null }
    const message = { author: 'Lou', avatar: person, ago: 'il y a 2 h', at: '27 décembre 2026 à 9h00' }
    const thread = {
      kind: 'comment', id: 30, canEdit: true, title: 'Fil de Lou', resolved: null, urls: { reply: '/map/comments/1/reply', toggle: '/map/comments/1/resolve' },
      messages: [{ ...message, id: 1, body: 'La clôture penche', root: true, removeUrl: null }, { ...message, id: 2, body: 'Réparée', root: false, removeUrl: '/map/comments/2' }],
    } as unknown as CommentProps
    await open(thread)
    expect(screen.getAllByRole('button', { name: 'Supprimer' })).toHaveLength(1)
    fetched.mockReturnValueOnce(reply({ sheet: { ...thread, resolved: 'Résolu le 27 décembre 2026 à 9h10' }, event: { type: 'saved', id: 30, layerId: '7' } }))
    fireEvent.click(screen.getByRole('button', { name: 'Marquer comme résolu' }))
    expect(await screen.findByRole('button', { name: 'Rouvrir' })).toBeTruthy()
    expect(sent(1)).toMatchObject({ url: '/map/comments/1/resolve', method: 'POST' })
  })

  it('propose les espèces connues, vide la variété quand l’espèce change, et sait en créer une', async () => {
    const plant = {
      kind: 'plant', id: null, canEdit: true, url: '/map/plants', title: 'Nouvelle plante', photos: [], accept: 'image/jpeg', audit: [],
      head: { number: null, species: null, latinName: null, status: 'Plantée', health: null, healthLabel: 'Santé inconnue', dead: false, stratum: null, stratumLabel: null, zone: null },
      values: { name: '', number: '', zone: '', status: 'planted', health: '', production: '', stratum: '', habit: '', population: '', nursery: '', stockType: '', plantCount: '', notionUrl: '',
        plantedOn: '2026-12-27', plantedYear: '', altitude: '', matureHeight: '', matureSpread: '', notes: '', speciesName: '', varietyName: 'Cox', purchasePrice: '' },
      choices: { statuses: [{ value: 'planted', label: 'Plantée' }], healths: [], productions: [], strata: [], habits: [], populations: [], stockTypes: [] },
      suggestions: { zones: ['Verger'], nurseries: [] }, speciesId: null, speciesUrl: '/map/species.json', varietiesUrl: '/map/species/__ID__/varieties.json', identifyUrl: null,
      mature: { height: '4', spread: '3' }, harvest: null, notes: null, tasks: null, placement: null,
    } satisfies PlantProps
    await open(plant)
    const species = screen.getByRole('combobox', { name: 'Espèce' })
    fetched.mockReturnValue(reply([{ id: 3, name: 'Pommier', latin_name: 'Malus domestica' }]))
    fireEvent.change(species, { target: { value: 'pom' } })
    const list = await screen.findByRole('listbox', { name: 'Espèce' })
    expect(within(list).getAllByRole('option').map((option) => option.textContent)).toEqual(['PommierMalus domestica', 'Créer « pom »'])
    fireEvent.keyDown(species, { key: 'ArrowDown' })
    fireEvent.keyDown(species, { key: 'Enter' })
    expect((species as HTMLInputElement).value).toBe('Pommier')
    expect((screen.getByRole('combobox', { name: 'Variété' }) as HTMLInputElement).value).toBe('')
    expect(fetched.mock.calls.at(-1)?.[0]).toBe('/map/species.json?q=pom')
  })

  it('écrit les noms comme Rails les lit', () => {
    expect(railsKeys({ speciesLatinName: 'x', name: 'y' })).toEqual({ species_latin_name: 'x', name: 'y' })
  })
})
