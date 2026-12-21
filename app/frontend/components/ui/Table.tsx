import { Link } from '@inertiajs/react'
import type { ReactNode } from 'react'

export type Column<T> = {
  key: string
  label: string
  render: (row: T) => ReactNode
  align?: 'left' | 'right'
  // Colonne d'actions : pas d'intitulé répété sur la carte du téléphone.
  actions?: boolean
  // Colonne triable : la clé que Rails comprend (`?tri=date&sens=desc`).
  sortKey?: string
}

export type TableSort = {
  key: string
  direction: 'asc' | 'desc'
  hrefFor: (key: string, direction: 'asc' | 'desc') => string
}

// Tableau de la nouvelle interface (`.ui-table`). Sous `md`, chaque ligne
// devient une carte : la règle des tableaux Finances (finance_tables.css,
// `data-stacked-table`), avec l'intitulé de colonne posé directement en
// `data-label` au lieu du contrôleur Stimulus `stacked-table`. Trop large, il
// défile de côté et sa première colonne reste visible : dans `footer`, ne pas
// étendre la première cellule (`colSpan`), elle ne se fixerait pas.
export function Table<T>({
  columns,
  rows,
  rowKey,
  caption,
  empty,
  footer,
  sort,
}: {
  columns: Column<T>[]
  rows: T[]
  rowKey: (row: T) => string | number
  caption?: string
  empty?: ReactNode
  footer?: ReactNode
  // Tri fait par Rails : chaque en-tête triable est un lien vers l'adresse
  // triée ; un second clic inverse le sens.
  sort?: TableSort
}) {
  if (rows.length === 0 && empty) return <>{empty}</>
  return (
    <div className="ui-table-wrap">
      <table className="ui-table" data-stacked-table="">
        {caption && <caption className="ui-sr">{caption}</caption>}
        <thead>
          <tr>
            {columns.map((column) => (
              <th
                key={column.key}
                scope="col"
                className={column.align === 'right' ? 'is-num' : undefined}
                aria-sort={sort && column.sortKey && sort.key === column.sortKey ? (sort.direction === 'asc' ? 'ascending' : 'descending') : undefined}
              >
                {column.actions ? (
                  <span className="ui-sr">{column.label}</span>
                ) : sort && column.sortKey ? (
                  <SortLink column={column} sort={sort} />
                ) : (
                  column.label
                )}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {rows.map((row) => (
            <tr key={rowKey(row)}>
              {columns.map((column) => (
                <td
                  key={column.key}
                  data-label={column.actions ? undefined : column.label}
                  className={column.align === 'right' ? 'is-num' : undefined}
                >
                  {column.render(row)}
                </td>
              ))}
            </tr>
          ))}
        </tbody>
        {footer && <tfoot>{footer}</tfoot>}
      </table>
    </div>
  )
}

function SortLink<T>({ column, sort }: { column: Column<T>; sort: TableSort }) {
  const key = column.sortKey as string
  const active = sort.key === key
  const next = active && sort.direction === 'asc' ? 'desc' : 'asc'
  return (
    <Link className={`ui-sort${active ? ' is-on' : ''}`} href={sort.hrefFor(key, next)} preserveState preserveScroll>
      {column.label}
      <svg viewBox="0 0 12 12" width="11" height="11" aria-hidden="true">
        {active ? (
          <path d={sort.direction === 'asc' ? 'M2.5 7.5 6 4l3.5 3.5' : 'M2.5 4.5 6 8l3.5-3.5'} fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" />
        ) : (
          <path d="M3 4.5 6 2l3 2.5M3 7.5 6 10l3-2.5" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round" />
        )}
      </svg>
    </Link>
  )
}
