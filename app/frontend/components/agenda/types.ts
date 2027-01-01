// Les props de l'agenda du Pôle Accueil, telles que les rend `Agenda::PageProps`.
import type { MergeUrls } from '../stays/StayMergeDialog'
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
  // Le Grand-Duc tient sur les deux lignes des gîtes.
  rows: number
  // Les gîtes de la maison, du haut vers le bas : pris ou pas. Vide ailleurs.
  house: boolean[]
  // La petite salle, puis la grande : prise ou pas. Vide hors des salles.
  halls: boolean[]
  contLeft: boolean
  contRight: boolean
  label: string
  href: string | null
  stay: { id: number; label: string | null; dates: string | null } | null
}

// Un gîte où personne ne dort, sur sa ligne.
export type FreeGite = { name: string; lane: number; start: number; span: number }

export type Week = { label: string; lanes: number; days: Cell[]; ribbons: RibbonData[]; free: FreeGite[] }

// Une réservation annoncée par Airbnb et pas (bien) encodée : `dates` = encodée
// à d'autres dates, `missing` = à encoder.
export type AirbnbReservation = {
  id: number
  start: string
  end: string
  title: string
  status: 'dates' | 'missing'
  statusLabel: string
  code: string | null
  label: string
  // Le séjour, sinon la page Airbnb ou la réservation ; null = on la lit seulement.
  stayUrl: string | null
  url: string | null
}

export type AirbnbLine = { reservations: AirbnbReservation[]; problem: string | null; settingsUrl: string | null }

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
  watch: { watchers: AvatarPerson[]; backups: AvatarPerson[] }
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
  airbnb: AirbnbLine
  selected: string
  // L'adresse nomme un jour : le tiroir s'ouvre d'office.
  opened: boolean
  day: DayPanel
  strip: Strip
  list: ListDay[]
  noteTypes: { value: string; label: string }[]
  urls: { newNote: string | null }
  // Les adresses de la fusion de séjours ; null = lecture seule.
  merge: MergeUrls | null
}
