import type { ReactNode } from 'react'

export type Column<T> = {
  key: string
  label: string
  render: (row: T) => ReactNode
  align?: 'left' | 'right'
  // Colonne d'actions : pas d'intitulé répété sur la carte du téléphone.
  actions?: boolean
}

// Tableau de la nouvelle interface (`.ui-table`). Sous `md`, chaque ligne
// devient une carte : la règle des tableaux Finances (finance_tables.css,
// `data-stacked-table`), avec l'intitulé de colonne posé directement en
// `data-label` au lieu du contrôleur Stimulus `stacked-table`.
export function Table<T>({
  columns,
  rows,
  rowKey,
  caption,
  empty,
  footer,
}: {
  columns: Column<T>[]
  rows: T[]
  rowKey: (row: T) => string | number
  caption?: string
  empty?: ReactNode
  footer?: ReactNode
}) {
  if (rows.length === 0 && empty) return <>{empty}</>
  return (
    <div className="ui-table-wrap">
      <table className="ui-table" data-stacked-table="">
        {caption && <caption className="ui-sr">{caption}</caption>}
        <thead>
          <tr>
            {columns.map((column) => (
              <th key={column.key} scope="col" className={column.align === 'right' ? 'is-num' : undefined}>
                {column.actions ? <span className="ui-sr">{column.label}</span> : column.label}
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
