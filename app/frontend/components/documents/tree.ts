import type { SelectOption } from '../ui'
import type { FolderNode } from './types'

// Le choix « Déplacer vers… » : la racine, puis chaque dossier avec son chemin,
// sans les dossiers qu'on déplace ni ce qu'ils contiennent.
export function choices(nodes: FolderNode[], moved: number[]): SelectOption[] {
  const rows: SelectOption[] = [{ value: 'root', label: 'Documents (racine)' }]
  const walk = (level: FolderNode[], path: string[]) =>
    level.forEach((node) => {
      if (moved.includes(node.id)) return
      const here = [...path, node.name]
      rows.push({ value: String(node.id), label: here.join(' › ') })
      walk(node.children, here)
    })
  walk(nodes, [])
  return rows
}
