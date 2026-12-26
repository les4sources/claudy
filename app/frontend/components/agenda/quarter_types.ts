// Le planning mural des Sourciers, tel que `Agenda::QuarterProps` (Ruby) l'envoie.
import type { Segment } from '../ui'

export type QuarterLabel = {
  id: number
  kind: 'backdrop' | 'presence' | 'moment'
  name: string
  color: string
  url: string
  time: string | null
  endsOn: string | null
  details: { category: string | null; moment: string; location: string | null; notes: string | null } | null
}

export type QuarterBar = { name: string; color: string; quiet: boolean; first: boolean; last: boolean }

export type QuarterDay = {
  date: string
  number: number
  weekday: string
  title: string
  monday: boolean
  weekend: boolean
  today: boolean
  past: boolean
  off: boolean
  cycle: { label: string; first: boolean; last: boolean } | null
  // Une case par couloir, vide quand rien n'y court ce jour-là.
  bars: (QuarterBar | null)[]
  labels: QuarterLabel[]
}

export type QuarterAdd = {
  url: string
  newUrl: string
  from: string
  groups: { label: string; categories: { id: number; name: string; color: string; hour: string }[] }[]
}

export type QuarterProps = {
  title: string
  jump: Segment[]
  months: { id: string; name: string; days: QuarterDay[] }[]
  add: QuarterAdd | null
}
