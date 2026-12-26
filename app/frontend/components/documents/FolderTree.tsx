// L'arbre des dossiers, à gauche : ouvert jusqu'au dossier qu'on regarde,
// chacun est un endroit où déposer.
import { Link } from '@inertiajs/react'
import { useState, type CSSProperties } from 'react'

import { Icon } from '../ui'
import { useDesk } from './Desk'
import type { FolderNode } from './types'

export function FolderTree({ inTrash = false }: { inTrash?: boolean }) {
  const { tree, path, urls, drop, here } = useDesk()
  const [turned, setTurned] = useState<Record<number, boolean>>({})
  const opened = new Set(path.map((folder) => folder.id))

  const level = (nodes: FolderNode[], depth: number) => (
    <ul className="ui-docs-tree-l">
      {nodes.map((node) => {
        const open = turned[node.id] ?? opened.has(node.id)
        return (
          <li key={node.id}>
            <div className="ui-docs-node-w" style={{ '--depth': depth } as CSSProperties}>
              {node.children.length > 0 ? (
                <button
                  type="button"
                  className="ui-docs-twist"
                  aria-expanded={open}
                  aria-label={`Sous-dossiers de ${node.name}`}
                  onClick={() => setTurned({ ...turned, [node.id]: !open })}
                >
                  <Icon name="right" size={14} />
                </button>
              ) : (
                <span className="ui-docs-twist-ph" />
              )}
              <Link href={node.url} className="ui-docs-node" aria-current={!inTrash && here.id === node.id ? 'page' : undefined} {...drop(node)}>
                <Icon name="folder" size={17} />
                <span className="ui-docs-node-t">{node.name}</span>
                {node.count > 0 && <span className="ui-docs-node-n">{node.count}</span>}
              </Link>
            </div>
            {open && node.children.length > 0 && level(node.children, depth + 1)}
          </li>
        )
      })}
    </ul>
  )

  return (
    <aside className="ui-docs-side">
      <nav className="ui-docs-tree" aria-label="Dossiers">
        <Link href={urls.root} className="ui-docs-node ui-docs-node-root" aria-current={!inTrash && here.id === null ? 'page' : undefined} {...drop({ id: null, name: 'Documents' })}>
          <Icon name="files" size={18} />
          <span className="ui-docs-node-t">Tous les documents</span>
          {tree.rootCount > 0 && <span className="ui-docs-node-n">{tree.rootCount}</span>}
        </Link>
        {tree.nodes.length > 0 ? level(tree.nodes, 0) : <p className="ui-docs-tree-empty">Aucun dossier pour l’instant.</p>}
        <div className="ui-docs-tree-foot">
          <Link href={urls.trash} className="ui-docs-node" aria-current={inTrash ? 'page' : undefined}>
            <Icon name="trash" size={18} />
            <span className="ui-docs-node-t">Corbeille</span>
            {tree.trashCount > 0 && <span className="ui-docs-node-n">{tree.trashCount}</span>}
          </Link>
        </div>
      </nav>
    </aside>
  )
}
