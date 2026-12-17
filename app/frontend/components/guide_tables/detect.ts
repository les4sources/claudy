// L'aperçu d'un import (Michael 2026-12-17) : dans les lignes d'un fichier,
// trouver la ligne des titres, garder ce qui est au-dessus comme description,
// et deviner le type de chaque colonne. L'humain corrige tout dans l'aperçu.
import { fold } from '../../utils/fold'
import { TYPE, capitalize, newColumnId, seedOptions } from './columns'
import type { Column, ColumnType } from './types'

export type ImportColumn = { index: number; name: string; type: ColumnType; values: string[] }

export type SheetAnalysis = {
  description: string
  columns: ImportColumn[]
  data: string[][]
}

// « Mag et Seb », « Mag, Seb », « Mag & Seb » : plusieurs personnes.
export const splitPeople = (text: string) =>
  text
    .split(/\s+et\s+|\s*[,;&+/\n]\s*/i)
    .map((part) => part.trim())
    .filter(Boolean)

// La ligne des titres : la première qui a au moins deux cellules remplies.
export function guessHeaderRow(rows: string[][]): number {
  const index = rows.findIndex((row) => row.filter((cell) => cell.trim()).length >= 2)
  return index === -1 ? 0 : index
}

// `firstNames` : prénoms des personnes de Claudy, pour reconnaître une colonne
// qui n'en contient que des noms.
export function detectType(name: string, values: string[], firstNames: Set<string> = new Set()): ColumnType {
  const key = fold(name)
  const filled = values.map((value) => value.trim()).filter(Boolean)
  const isPeople = (value: string) => {
    const parts = splitPeople(value)
    return parts.length > 0 && parts.every((part) => firstNames.has(fold(part)))
  }
  if (/\btel|phone|gsm/.test(key)) return 'phone'
  if (/mail/.test(key)) return 'email'
  if (/cout|prix|montant|budget/.test(key)) return 'money'
  if (/synology|dossier/.test(key)) return 'folder'
  if (/doc|lien|url/.test(key)) return 'link'
  if (/\b(suivi|qui|responsable|referent)/.test(key) || (filled.length > 0 && filled.every(isPeople))) return 'person'
  if (/periodicite|frequence|statut|etat/.test(key)) return 'select'
  if (/tache|remarque|note|description|commentaire/.test(key)) return 'long'
  const distinct = new Set(filled)
  if (filled.length >= 4 && distinct.size <= 8 && distinct.size * 2 < filled.length) return 'select'
  return 'text'
}

export function analyseSheet(rows: string[][], headerIndex: number, firstNames?: Set<string>): SheetAnalysis {
  const header = rows[headerIndex] ?? []
  const data = rows.slice(headerIndex + 1).filter((row) => row.some((cell) => cell.trim()))
  const width = Math.max(header.length, ...data.map((row) => row.length), 0)
  const description = rows
    .slice(0, headerIndex)
    .map((row) => row.filter((cell) => cell.trim()).join(' '))
    .filter(Boolean)
    .join('\n')
  const columns = Array.from({ length: width }, (_, index) => {
    const raw = (header[index] ?? '').trim()
    const values = data.map((row) => row[index] ?? '')
    return { index, name: capitalize(raw) || `Colonne ${index + 1}`, type: detectType(raw, values, firstNames), values }
  })
  return { description, columns, data }
}

// Les colonnes retenues et leurs lignes, prêtes pour le serveur : une liste
// de choix reçoit ses options, une personne part en texte (« Mag et Seb »),
// le serveur la rapproche des personnes de Claudy.
export function buildImport(
  analysis: SheetAnalysis,
  chosen: { index: number; type: ColumnType; keep: boolean }[],
  target?: Column[],
): { columns: Column[]; rows: { values: Record<string, string> }[] } {
  const kept = chosen.filter((choice) => choice.keep)
  const columns: Column[] = kept.map((choice) => {
    const source = analysis.columns[choice.index]
    const existing = target?.find((column) => fold(column.name) === fold(source.name))
    if (existing) return existing
    return {
      id: newColumnId(),
      name: source.name,
      type: choice.type,
      options: choice.type === 'select' ? seedOptions(source.values) : [],
      width: TYPE[choice.type].width,
    }
  })
  const rows = analysis.data.map((row) => {
    const values: Record<string, string> = {}
    kept.forEach((choice, position) => {
      const value = (row[choice.index] ?? '').trim()
      if (value) values[columns[position].id] = value
    })
    return { values }
  })
  return { columns, rows }
}
