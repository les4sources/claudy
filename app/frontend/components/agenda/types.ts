// Les props de l'agenda du Pôle Accueil, telles que les rend `Agenda::PageProps`.
import type { AvatarPerson, IconName, Platform, StatusKind } from '../ui'

export type Note = {
  id: number
  body: string
  color: string
  type: string | null
  date: string
  dayLabel: string
  // null = on la lit sans pouvoir la modifier.
  url: string | null
}

export type Cell = {
  date: string
  number: number
  short: string
  label: string
  today: boolean
  out: boolean
  href: string
  watch: string | null
  watchers: AvatarPerson[]
  notes: Note[]
}

export type RibbonData = {
  key: string
  title: string
  detail: string | null
  status: string
  family: string
  icon: IconName | null
  platform: Platform | null
  // En demi-journées, de 0 (lundi matin) à 13.
  start: number
  span: number
  lane: number
  contLeft: boolean
  contRight: boolean
  label: string
  href: string | null
  stay: { id: number; label: string | null; dates: string | null } | null
}

export type Week = { label: string; lanes: number; days: Cell[]; ribbons: RibbonData[] }

export type DayPanel = {
  date: string
  title: string
  tag: string | null
  free: string
  watch: { label: string; watchers: AvatarPerson[]; backups: AvatarPerson[]; more: number }
  groups: { title: string; entries: { label: string; stayUrl: string | null; people: number | null }[] }[]
  spaces: { label: string; when: string | null }[]
  meals: { label: string; covers: number | null }[]
  notes: Note[]
  sheetUrl: string
  newStayUrl: string | null
}

export type Strip = {
  title: string
  previous: string
  next: string
  days: { date: string; letter: string; number: number; label: string; today: boolean; dots: number; href: string }[]
}

export type ListDay = {
  date: string
  title: string
  entries: {
    time: string | null
    kind: string
    title: string
    detail: string | null
    status: { kind: StatusKind; label: string } | null
    stayUrl: string | null
    event: boolean
  }[]
}

export type AgendaProps = {
  month: string
  title: string
  jump: { label: string; title: string; href: string; current: boolean }[]
  weeks: Week[]
  pastWeeks: number
  selected: string
  // L'adresse nomme un jour : le tiroir s'ouvre d'office.
  opened: boolean
  day: DayPanel
  strip: Strip
  list: ListDay[]
  noteTypes: { value: string; label: string }[]
  urls: { newNote: string | null }
  // Le mode fusion (Slim et Stimulus) ; null = lecture seule.
  merge: { setupUrl: string; previewUrl: string; reset: boolean; toolbar: string; dialogs: string } | null
}
