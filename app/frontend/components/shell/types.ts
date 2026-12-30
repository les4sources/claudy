import type { AvatarPerson, IconName, StatusKind } from '../ui'

// La coquille telle que `Shell::Props` l'envoie à chaque écran.
export type Shell = {
  homeUrl: string
  title: string
  fullScreen: boolean
  groups: { label: string | null; entries: NavEntry[] }[]
  footer: NavEntry[]
  tabKeys: string[]
  subnavs: SubnavBar[]
  account: Account
  // `null` : un compte externe n’a pas la recherche.
  searchUrl: string | null
  // La messagerie est ouverte à ce compte.
  messenger: boolean
}

export type NavEntry = { key: string; label: string; icon: IconName; url: string; count: number | null; current: boolean }

export type SubnavBar = { id: string; label: string; entries: SubnavEntry[] }

// Un lien, ou un menu de liens. `icon` : seul le pictogramme se voit.
export type SubnavEntry = SubnavLink | SubnavMenu
type SubnavBase = { label: string; current: boolean; count?: number | null; icon?: IconName; aside?: boolean }
export type SubnavLink = SubnavBase & { path: string; hint?: string | null; entries?: undefined }
export type SubnavMenu = SubnavBase & { id: string; entries: SubnavLink[]; path?: undefined }

export type Account = {
  person: AvatarPerson
  roles: string
  dashboardUrl: string
  links: { label: string; icon: IconName; url: string }[]
  signOutUrl: string
}

// Les résultats de la palette (`Shell::SearchProps`).
export type SearchResults = { groups: { label: string; items: SearchItem[] }[]; empty: string | null }
export type SearchItem = {
  label: [text: string, found: boolean][]
  hint: string | null
  url: string
  icon?: IconName
  person?: AvatarPerson
  number?: string
  status?: { kind: StatusKind; label: string }
}
