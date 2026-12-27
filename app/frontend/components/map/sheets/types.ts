// Les fiches ouvertes depuis la carte, telles que `Maps::Sheets` les écrit.
import type { SheetEvent } from '../../../utils/map_engine'
import type { AvatarPerson, Photo, SelectOption } from '../../ui'
import type { HarvestWindow } from '../types'

export type SheetPhoto = Photo & { removeUrl: string }
export type Values = Record<string, string>
export type Point = { lat: number | null; lng: number | null }

export type Task = {
  id: number
  url: string
  label: string
  sector: string
  sectorLabel: string
  frequency: string
  notes: string
  months: number[]
}
export type TaskList = { list: Task[]; createUrl: string; notebookUrl: string; sector: string; sectors: SelectOption[]; empty: string }

export type VoiceNote = {
  id: number
  date: string
  at: string
  author: string | null
  duration: number | null
  body: string | null
  audioUrl: string
  url: string
}

export type Unifi = {
  reason: string | null
  devices: SelectOption[]
  device: { status: 'online' | 'offline' | 'unknown'; statusLabel: string; model: string | null; ip: string | null; seenAt: string | null } | null
}

type Common = { id: number | null; canEdit: boolean; title: string }
type Editable = Common & { url: string; values: Values; photos: SheetPhoto[]; accept: string; audit: string[] }

export type FeatureProps = Editable & {
  kind: 'feature'
  layer: { id: string; kind: string; network: string | null; label: string; color: string | null }
  featureKind: string
  missingTranslations: string[]
  venueKeys: string[]
  choices: {
    nodeTypes: SelectOption[]
    waterSources: SelectOption[]
    nonPotable: string[]
    equipments: SelectOption[]
    gauges: SelectOption[]
    access: SelectOption[]
    icons: SelectOption[]
    venues: { name: string; options: SelectOption[] }[]
  }
  unifi: Unifi | null
  length: number | null
  tasks: TaskList | null
  voiceNotes: { createUrl: string; list: VoiceNote[] } | null
}

export type Harvest = {
  windows: HarvestWindow[]
  // Celles de l'espèce, tant que la plante n'a pas les siennes.
  inherited: boolean
  species: string | null
  parts: SelectOption[]
  url: string
  customizeUrl: string
}

export type DatedNote = { id: number; date: string; author: string | null; body: string; url: string }

export type PlantProps = Editable & {
  kind: 'plant'
  head: {
    number: string | null
    species: string | null
    latinName: string | null
    status: string
    health: string | null
    healthLabel: string
    dead: boolean
    stratum: string | null
    stratumLabel: string | null
    zone: string | null
  }
  choices: Record<'statuses' | 'healths' | 'productions' | 'strata' | 'habits' | 'populations' | 'stockTypes', SelectOption[]>
  suggestions: { zones: string[]; nurseries: string[] }
  speciesId: number | null
  speciesUrl: string
  varietiesUrl: string
  identifyUrl: string | null
  mature: { height: string; spread: string }
  harvest: Harvest | null
  notes: { createUrl: string; today: string; list: DatedNote[] } | null
  tasks: TaskList | null
  placement: { featureId: number | null; placed: boolean; dead: boolean; unplaceUrl: string | null } | null
}

export type CommentNewProps = { kind: 'commentNew'; title: string; canEdit: boolean; url: string; point: Point }
export type CommentProps = Common & {
  kind: 'comment'
  resolved: string | null
  messages: { id: number; author: string; avatar: AvatarPerson; ago: string; at: string; body: string; root: boolean; removeUrl: string | null }[]
  urls: { reply: string; toggle: string } | null
}

export type ObservationProps = Editable & {
  kind: 'observation'
  removeUrl: string | null
  point: Point
  maxLength: number
  today: string
  realms: SelectOption[]
  observers: SelectOption[]
  suggestionsUrl: string
  imported: { observer: string | null; photosCount: number; url: string | null } | null
  remotePhotos: Photo[]
}

export type BioindicatorProps = Editable & {
  kind: 'bioindicator'
  removeUrl: string | null
  point: Point
  today: string
  status: { agronomy: string | null; pending: boolean; label: string; detail: string | null; requestUrl: string | null } | null
  analysis: {
    summary: string
    indicators: { key: string; label: string; strength: number; strengthLabel: string }[]
    advice: string | null
    species: { name: string; latinName: string | null; detail: string; note: string | null; agronomy: string | null; facts: { label: string; value: string }[] }[]
    caution: string
  } | null
}

export type VenueGroup = {
  arriving: boolean
  departing: boolean
  name: string
  facts: { label: string; value: string }[]
  event?: { name: string; url: string } | null
  lists: { title: string; items: string[] }[]
  notes: string[]
  // Vrai : `url` ouvre la fiche du séjour ; sinon une ancienne réservation.
  stay: boolean
  url: string
}
export type VenueProps = {
  kind: 'venue'
  id: number
  canEdit: boolean
  title: string
  day: string
  venues: { name: string; groups: VenueGroup[]; free: { label: string; name: string | null; dates: string | null } | null }[]
  editUrl: string
}

export type Sheet = FeatureProps | PlantProps | CommentNewProps | CommentProps | ObservationProps | BioindicatorProps | VenueProps

export type Answer = { sheet?: Sheet | null; event?: SheetEvent | null; notice?: string | null; errors?: string[] }
