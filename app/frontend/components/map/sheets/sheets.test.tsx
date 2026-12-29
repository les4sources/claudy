import { fireEvent, render, screen, waitFor, within } from '@testing-library/react'
import { beforeEach, describe, expect, it, vi } from 'vitest'

import type { MapEngine, MapOptions, MapState } from '../../../utils/map_engine'
import { railsKeys } from './api'
import { SheetHost } from './SheetHost'
import type { Answer, CommentProps, FeatureProps, ObservationProps } from './types'

const reply = (body: object, status = 200) =>
  Promise.resolve(new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/vnd.claudy.sheet+json' } }))

const fetched = vi.fn<(url: string, init: RequestInit) => Promise<Response>>()
const engine = { onSheetEvent: vi.fn(), closePanel: vi.fn(), loadLayer: vi.fn(), openPanel: vi.fn() }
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
  kind: 'feature', id: 20, canEdit: true, url: '/map/features/20', title: 'La prairie du bas', photos: [], accept: 'image/jpeg', maxSize: 1000, audit: ['Créé le 3 mai 2026'],
  layer: { id: '2', kind: 'management', network: null, label: 'Gestion', color: null },
  featureKind: 'zone', missingTranslations: [], venueKeys: [],
  values: {
    name: 'La prairie du bas', nameEn: '', nameNl: '', description: '', descriptionEn: '', descriptionNl: '', managementNotes: '',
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

  it('propose les espèces déjà relevées', async () => {
    const observation = {
      kind: 'observation', id: null, canEdit: true, url: '/map/observations', removeUrl: null, title: 'Nouveau relevé', photos: [], remotePhotos: [], accept: 'image/jpeg', maxSize: 1000, audit: [],
      point: { lat: 50.3, lng: 4.9 }, maxLength: 120, today: '2026-12-29', realms: [{ value: 'fauna', label: 'Faune' }], observers: [], imported: null,
      suggestionsUrl: '/map/observations/species.json',
      values: { realm: 'fauna', speciesCommon: '', speciesLatin: '', observedOn: '2026-12-29', count: '', observerId: '', description: '' },
    } as unknown as ObservationProps
    await open(observation)
    const species = screen.getByRole('combobox', { name: /Espèce/ })
    fetched.mockReturnValue(reply([{ common: 'Chevêche d’Athéna', latin: 'Athene noctua', realm: 'fauna' }]))
    fireEvent.change(species, { target: { value: 'chev' } })
    const list = await screen.findByRole('listbox', { name: /Espèce/ })
    expect(within(list).getAllByRole('option')[0].textContent).toContain('Chevêche d’Athéna')
    expect(fetched.mock.calls.at(-1)?.[0]).toContain('/map/observations/species.json?')
  })

  it('met en forme les notes d’un réseau, sans fichier et sans consigne à part', async () => {
    const node = { ...FEATURE, layer: { id: '1', kind: 'network', network: 'water', label: 'Eau', color: '#2563EB' }, featureKind: 'node', tasks: null, values: { ...FEATURE.values, description: '<p>Un quart de tour</p>' } }
    await open(node)
    const editor = document.querySelector('lexxy-editor') as HTMLElement & { value: string }
    expect(editor.getAttribute('attachments')).toBe('false')
    expect(editor.getAttribute('value')).toBe('<p>Un quart de tour</p>')
    expect(screen.queryByLabelText(/Consigne/)).toBeNull()
    editor.value = '<p>Un <strong>demi</strong>-tour</p>'
    fireEvent(editor, new Event('lexxy:change'))
    fetched.mockReturnValueOnce(reply({ sheet: node }))
    fireEvent.click(screen.getByRole('button', { name: 'Enregistrer' }))
    await waitFor(() => expect(fetched).toHaveBeenCalledTimes(2))
    expect(sent(1).body.map_feature.description).toBe('<p>Un <strong>demi</strong>-tour</p>')
    expect(sent(1).body.map_feature).not.toHaveProperty('instructions')
  })

  it('montre une vidéo à lire, et refuse un fichier trop lourd avant l’envoi', async () => {
    const film = { id: 7, url: '/map/features/20/photos/7/video', thumbUrl: null, video: true, alt: 'La vanne', removeUrl: '/map/features/20/photos/7' }
    await open({ ...FEATURE, photos: [film] })
    fireEvent.click(screen.getByRole('button', { name: 'Lire la vidéo : La vanne' }))
    const player = document.querySelector('video[controls]') as HTMLVideoElement
    expect(player.getAttribute('src')).toBe(film.url)
    fireEvent.error(player)
    expect(screen.getByRole('link', { name: 'Télécharge-la' }).getAttribute('href')).toBe(`${film.url}?download=1`)
    const heavy = new File([new Uint8Array(2000)], 'long.mp4', { type: 'video/mp4' })
    fireEvent.change(document.querySelector('.ui-ms-pick input') as HTMLInputElement, { target: { files: [heavy] } })
    expect(screen.getByText(/« long.mp4 » dépasse/)).toBeTruthy()
  })

  it('écrit les noms comme Rails les lit', () => {
    expect(railsKeys({ speciesLatinName: 'x', name: 'y' })).toEqual({ species_latin_name: 'x', name: 'y' })
  })
})
