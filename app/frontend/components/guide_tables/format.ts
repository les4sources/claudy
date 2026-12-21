// L'affichage d'une cellule : montants, liens vers le Guide, personnes.
import type { AvatarPerson } from '../ui'
import type { CellValue, GuidePageLink, Person, PersonValue } from './types'

export function moneyLabel(value: string): string {
  const cleaned = value.replace(/\s|€|eur/gi, '').replace(',', '.')
  const amount = Number(cleaned)
  if (!cleaned || Number.isNaN(amount)) return value
  return `${amount.toLocaleString('fr-BE', { minimumFractionDigits: amount % 1 ? 2 : 0, maximumFractionDigits: 2 })} €`
}

// `guide:12` → la page 12 du Guide ; une adresse web reste une adresse.
export function guidePageId(value: CellValue): number | null {
  const match = typeof value === 'string' ? /^guide:(\d+)$/.exec(value) : null
  return match ? Number(match[1]) : null
}

export const isUrl = (value: string) => /^https?:\/\/\S+$/i.test(value.trim())

export function resolvePage(value: CellValue, pages: GuidePageLink[]): GuidePageLink | null {
  const id = guidePageId(value)
  return id ? (pages.find((page) => page.id === id) ?? null) : null
}

const TONES = ['o', 'g', 'b', 'y', 'sand']

export function freePerson(name: string): AvatarPerson {
  const sum = Array.from(name).reduce((total, char) => total + char.charCodeAt(0), 0)
  return {
    name,
    initials: name.split(/[\s-]+/).slice(0, 2).map((part) => part[0]).join('').toUpperCase() || '?',
    tone: TONES[sum % TONES.length],
    photoUrl: null,
  }
}

export function peopleOf(value: CellValue, people: Person[]): AvatarPerson[] {
  if (!Array.isArray(value)) return typeof value === 'string' && value ? [freePerson(value)] : []
  return value.map((item: PersonValue) =>
    typeof item === 'number' ? (people.find((person) => person.id === item) ?? freePerson(`#${item}`)) : freePerson(item),
  )
}

// Le texte d'une cellule, pour trier et pour la recherche d'un lien.
export function plainText(value: CellValue, people: Person[], pages: GuidePageLink[]): string {
  if (Array.isArray(value)) return peopleOf(value, people).map((person) => person.name).join(', ')
  if (!value) return ''
  return resolvePage(value, pages)?.title ?? value
}
