// Les types de colonne d'un tableau du Guide : libellé, largeur par défaut et
// pictogramme (tracés 24×24, comme la maquette validée).
import { fold } from '../../utils/fold'
import type { ChoiceOption, Column, ColumnType, Tint } from './types'

export const COLUMN_TYPES: { id: ColumnType; label: string; width: number; icon: string }[] = [
  { id: 'text', label: 'Texte court', width: 170, icon: 'M4 7V5h16v2M9 19h6M12 5v14' },
  { id: 'long', label: 'Texte long', width: 300, icon: 'M4 6h16M4 10h16M4 14h10M4 18h7' },
  { id: 'select', label: 'Liste de choix', width: 170, icon: 'M21 12a9 9 0 1 1-18 0 9 9 0 0 1 18 0zM8 11l4 4 4-4' },
  { id: 'person', label: 'Personne', width: 160, icon: 'M20 21a8 8 0 0 0-16 0M12 13a5 5 0 1 0 0-10 5 5 0 0 0 0 10z' },
  {
    id: 'phone',
    label: 'Téléphone',
    width: 150,
    icon: 'M5 4h4l2 5-2.5 1.5a11 11 0 0 0 5 5L15 13l5 2v4a2 2 0 0 1-2 2A16 16 0 0 1 3 6a2 2 0 0 1 2-2z',
  },
  { id: 'email', label: 'Email', width: 210, icon: 'M4 5h16a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2zM22 7l-10 7L2 7' },
  { id: 'money', label: 'Montant (€)', width: 120, icon: 'M18 7a7 7 0 1 0 0 10M4 10h9M4 14h9' },
  {
    id: 'link',
    label: 'Lien ou chapitre',
    width: 200,
    icon: 'M10 13a5 5 0 0 0 7.5.5l3-3a5 5 0 0 0-7-7l-1.7 1.7M14 11a5 5 0 0 0-7.5-.5l-3 3a5 5 0 0 0 7 7l1.7-1.7',
  },
  { id: 'folder', label: 'Dossier Synology', width: 200, icon: 'M22 19a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h5l2 3h9a2 2 0 0 1 2 2z' },
]

export const TYPE = Object.fromEntries(COLUMN_TYPES.map((type) => [type.id, type])) as Record<
  ColumnType,
  (typeof COLUMN_TYPES)[number]
>

export const TINTS: Tint[] = ['blue', 'green', 'yellow', 'red', 'orange', 'grey']

export const BOOK_ICON = 'M2 4h7a3 3 0 0 1 3 3v14a2 2 0 0 0-2-2H2zM22 4h-7a3 3 0 0 0-3 3v14a2 2 0 0 1 2-2h8z'
export const PIN_ICON = 'M12 17v5M9 3h6l-1 7 4 3v2H6v-2l4-3z'
export const GLOBE_ICON = 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM3 12h18M12 3a14 14 0 0 1 0 18M12 3a14 14 0 0 0 0 18'
export const PLUS_ICON = 'M12 5v14M5 12h14'

// Un identifiant de colonne : lettres minuscules et chiffres (le serveur les
// garde tels quels, en clé des valeurs de chaque ligne).
export function newColumnId(): string {
  return Math.random().toString(36).slice(2, 10).padEnd(8, '0')
}

export function newColumn(name: string, type: ColumnType = 'text'): Column {
  return { id: newColumnId(), name, type, options: [], width: TYPE[type].width }
}

// « periodicité » → « Periodicité » : un titre de colonne commence par une capitale.
export const capitalize = (text: string) => (text ? text.charAt(0).toUpperCase() + text.slice(1) : text)

// Les options d'une liste de choix, une par valeur distincte, teintes en rotation.
export function seedOptions(values: string[], existing: ChoiceOption[] = []): ChoiceOption[] {
  const known = new Set(existing.map((option) => option.label))
  const fresh = Array.from(new Set(values.map((value) => value.trim()).filter(Boolean))).filter((value) => !known.has(value))
  return [...existing, ...fresh.map((label, index) => ({ label, tint: TINTS[(existing.length + index) % TINTS.length] }))]
}

// Les colonnes figées et leur décalage depuis la gauche (après la colonne des numéros).
export const NUMBER_WIDTH = 84

export function stickyOffsets(columns: Column[], frozen: number): number[] {
  const offsets: number[] = []
  let left = NUMBER_WIDTH
  columns.forEach((column, index) => {
    offsets.push(index < frozen ? left : -1)
    if (index < frozen) left += column.width
  })
  return offsets
}

export const sameText = (a: string, b: string) => fold(a) === fold(b)
