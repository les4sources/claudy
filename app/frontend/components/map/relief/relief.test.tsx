import { act, fireEvent, render, screen, within } from '@testing-library/react'
import { beforeEach, describe, expect, it, vi } from 'vitest'

import type { Design, ReliefOptions, ReliefState } from '../../../utils/map_relief_engine'
import { formatDepth, formatDuration, formatHour, formatHours, formatVolume } from '../../../utils/map_relief_format'
import { ReliefShell } from './ReliefShell'
import type { Props } from './types'

// La scène 3D ne tourne pas ici : un double retient les gestes et publie l'état
// qu'on lui dicte.
const engine = vi.hoisted(() => ({
  calls: [] as unknown[][],
  publish: (_change: (state: ReliefState) => Partial<ReliefState>) => {},
}))

vi.mock('../../../utils/map_relief_engine', async (original) => {
  const actual = await original<typeof import('../../../utils/map_relief_engine')>()
  class ReliefEngine {
    constructor(_viewport: unknown, options: ReliefOptions, onChange: (state: ReliefState) => void) {
      let state = { ...actual.initialState(options), loading: null }
      engine.publish = (change) => {
        state = { ...state, ...change(state) } as typeof state
        onChange(state)
      }
      return new Proxy(this, {
        get: (target, name) =>
          name in target ? Reflect.get(target, name) : (...args: unknown[]) => void engine.calls.push([name, ...args]),
      })
    }
    start() {
      engine.publish(() => ({}))
      return Promise.resolve()
    }
    destroy() {}
  }
  return { ...actual, ReliefEngine }
})

const options: ReliefOptions = {
  meta: { cols: 2, rows: 2, west: 0, north: 0, step: 1, cellSizeM: 1, zMin: 100, zUnit: 0.01, nodata: 65535 },
  surfaceMeta: {},
  domain: null,
  layers: [],
  plantsLayer: null,
  urls: { grid: '/grid', texture: null, surface: '/surface', landcover: '/landcover', features: '/features', designs: '/designs' },
}
const props: Props = { relief: options, canEdit: true, mapUrl: '/map', downloadedOn: '3 octobre 2026', today: '2026-12-27' }
const mare: Design = { id: 7, name: 'Mare 1', type: 'pond', enabled: true, length: 0, radius: 5, depth: 1.5, capacity: 82, water: null }

function open(tab: string, screenProps: Partial<Props> = {}, urls: Partial<ReliefOptions['urls']> = {}) {
  const relief = { ...options, urls: { ...options.urls, ...urls } }
  render(<ReliefShell options={relief} screen={{ ...props, ...screenProps }} />)
  fireEvent.click(screen.getByRole('tab', { name: tab }))
}
const publish = (patch: Partial<ReliefState>) => act(() => engine.publish(() => patch))
const press = (name: string) => fireEvent.click(screen.getByRole('button', { name }))
const pressed = (name: string) => screen.getByRole('button', { name }).getAttribute('aria-pressed')

beforeEach(() => {
  engine.calls = []
})

describe('Le relief 3D : la vue', () => {
  it('demande un fond au moteur, puis montre celui que l’état donne', () => {
    open('Vue')
    press('Gel')
    expect(engine.calls).toContainEqual(['setBase', 'frost'])

    act(() => engine.publish((state) => ({ settings: { ...state.settings, base: 'frost' } })))
    expect(pressed('Gel')).toBe('true')
    expect(pressed('Ortho 2026')).toBe('false')
    expect(screen.getByText(/l’air froid coule comme l’eau/)).toBeTruthy()
  })

  it('ne propose pas ce que les fichiers installés ne permettent pas', () => {
    open('Vue', {}, { surface: null, landcover: null })
    expect(screen.queryByRole('button', { name: 'Végétation' })).toBeNull()
    expect(screen.queryByRole('button', { name: 'Occupation' })).toBeNull()
    expect(screen.queryByRole('checkbox', { name: /Arbres et toits/ })).toBeNull()

    fireEvent.click(screen.getByRole('tab', { name: 'Soleil' }))
    expect(screen.getByText(/seules les ombres du relief comptent/)).toBeTruthy()
  })

  it('montre ce qu’on sait du point touché, avec la fiche quand c’est une plante', () => {
    open('Vue')
    publish({ probe: { title: 'Pommier', lines: ['En place'], plantId: 12 } })
    const probe = screen.getByRole('complementary', { name: 'Le point touché' })
    expect(within(probe).getByRole('link', { name: 'Ouvrir la fiche' }).getAttribute('href')).toBe('/map?plant=12')

    fireEvent.click(within(probe).getByRole('button', { name: 'Fermer' }))
    expect(engine.calls).toContainEqual(['closeProbe'])
  })
})

describe('Le relief 3D : l’eau', () => {
  it('fait pleuvoir, et montre ce que ça donne', () => {
    open('Eau')
    press('Faire pleuvoir')
    expect(engine.calls).toContainEqual(['togglePlay'])
    expect(screen.queryByRole('button', { name: 'Recommencer' })).toBeNull()

    act(() =>
      engine.publish((state) => ({
        rain: { ...state.rain, playing: true, time: 200, summary: 'Il pleut : 30 mm/h', stats: [{ label: 'Pluie tombée', value: '82 m³' }] },
      })),
    )
    expect(screen.getByRole('button', { name: 'Pause' })).toBeTruthy()
    expect(screen.getByText('3 min 20')).toBeTruthy()
    expect(screen.getByText('82 m³')).toBeTruthy()
    press('Recommencer')
    expect(engine.calls).toContainEqual(['resetRain'])
  })

  it('demande le rythme du sol seulement sans l’occupation du sol', () => {
    open('Eau')
    expect(screen.queryByText('Le sol boit')).toBeNull()
    publish({ hasLandcover: false })
    expect(screen.getByText('Le sol boit')).toBeTruthy()
  })

  it('pose un aménagement avec ses cotes', () => {
    open('Eau')
    press('Mare')
    expect(engine.calls).toContainEqual(['chooseTool', 'pond'])
    publish({ tool: 'pond', designHint: 'Clique le centre de la mare sur le terrain.' })
    fireEvent.click(within(screen.getByRole('group', { name: 'Rayon' })).getByRole('button', { name: '8 m' }))
    expect(engine.calls).toContainEqual(['setDesignOption', 'radius', 8])
  })

  it('ne supprime un aménagement qu’après confirmation', () => {
    open('Eau')
    publish({ designs: [mare] })
    expect(screen.getByText('rayon 5 m, 1,5 m de fond · retient jusqu’à 82 m³')).toBeTruthy()

    press('Supprimer Mare 1')
    expect(engine.calls.map(([name]) => name)).not.toContain('removeDesign')
    press('Supprimer')
    expect(engine.calls).toContainEqual(['removeDesign', 7])
  })

  it('en lecture seule, montre les aménagements sans rien à y faire', () => {
    open('Eau', { canEdit: false })
    expect(screen.queryByText('Aménagements à l’essai')).toBeNull()

    publish({ designs: [mare] })
    expect(screen.getByText('Mare 1')).toBeTruthy()
    expect(screen.queryByRole('checkbox', { name: 'Compter Mare 1' })).toBeNull()
    expect(screen.queryByRole('button', { name: 'Supprimer Mare 1' })).toBeNull()
    expect(screen.queryByRole('group', { name: 'En poser un' })).toBeNull()
  })
})

describe('Le relief 3D : la Niva', () => {
  it('se prend, se pose et se conduit au doigt', () => {
    open('Niva')
    press('Prendre la Niva')
    expect(engine.calls).toContainEqual(['toggleNiva'])

    act(() => engine.publish((state) => ({ niva: { ...state.niva, active: true, hud: { speed: '32', info: 'Pente 4 %', message: null, stuck: false } } })))
    expect(screen.getByRole('button', { name: 'Ranger la Niva' })).toBeTruthy()
    expect(screen.getByText('32')).toBeTruthy()

    const forward = screen.getByRole('button', { name: 'Avancer' })
    fireEvent.pointerDown(forward)
    fireEvent.pointerUp(forward)
    expect(engine.calls).toContainEqual(['steerNiva', 'up', true])
    expect(engine.calls).toContainEqual(['steerNiva', 'up', false])
  })
})

it('écrit les mesures en clair', () => {
  expect(formatHour(845)).toBe('14h05')
  expect(formatHours(16.25)).toBe('16 h 15')
  expect(formatDuration(3725)).toBe('1 h 02')
  expect(formatVolume(4.26)).toBe('4,3 m³')
  expect(formatDepth(0.004)).toBe('4 mm')
  expect(formatDepth(0.42)).toBe('42 cm')
})
