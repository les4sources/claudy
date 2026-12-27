import { Link, router } from '@inertiajs/react'
import { Fragment, type HTMLAttributes, type ReactNode } from 'react'

import { keep } from '../../utils/visits'
import { SearchableSelect } from './SearchableSelect'

export type Column<T> = {
  key: string
  label: string
  render: (row: T) => ReactNode
  align?: 'left' | 'right'
  // Colonne d'actions : pas d'intitulé répété sur la carte du téléphone.
  actions?: boolean
  // Colonne triable : la clé que Rails comprend (`?tri=date&sens=desc`).
  sortKey?: string
  // Intitulé lu mais pas montré (une barre de répartition, une vignette).
  hideLabel?: boolean
  // Sa place sur la carte du téléphone : `title` (première colonne par
  // défaut), `aside` (à droite du titre, le chiffre qui compte), `line` (à la
  // suite, précédé de son intitulé : le défaut), `bare` (à la suite, sans
  // intitulé : un statut, une étiquette), `hide` (rien).
  mobile?: 'title' | 'aside' | 'line' | 'bare' | 'hide'
}

export type TableSort = {
  key: string
  direction: 'asc' | 'desc'
  hrefFor: (key: string, direction: 'asc' | 'desc') => string
}

// Le pied : un libellé (« Total des 8 séjours ») et, par colonne, son total.
export type TableTotals = { label: ReactNode; values: Record<string, ReactNode> }

// Tableau de la nouvelle interface (`.ui-table`). Trop large, il défile de côté
// et sa première colonne reste visible.
//
// Sur téléphone (sous 768 px), chaque ligne devient une carte de deux ou trois
// lignes : le titre (première colonne) avec le chiffre qui compte (`aside`) et
// le menu, puis le reste à la suite. `mobile` range chaque colonne ; sans rien
// dire, c'est déjà lisible. Le tri, dans les en-têtes sur ordinateur, passe
// dans une liste au-dessus des cartes.
export function Table<T>({
  columns,
  rows,
  rowKey,
  caption,
  empty,
  totals,
  sort,
  detail,
  rowClass,
  rowProps,
  group,
}: {
  columns: Column<T>[]
  rows: T[]
  rowKey: (row: T) => string | number
  caption?: string
  empty?: ReactNode
  totals?: TableTotals
  // Tri fait par Rails : chaque en-tête triable est un lien vers l'adresse
  // triée ; un second clic inverse le sens.
  sort?: TableSort
  // Ligne dépliée : ce qui s'ouvre dessous, sur toute la largeur (`null` =
  // repliée). L'écran tient l'état et pose le bouton (`aria-expanded`).
  detail?: (row: T) => ReactNode
  rowClass?: (row: T) => string | undefined
  // Attributs posés sur la ligne (ouvrir la fiche d'un séjour au clic).
  rowProps?: (row: T) => HTMLAttributes<HTMLTableRowElement>
  // Lignes déjà triées, rangées sous un intertitre (« Décembre 2026 ») : il
  // s'écrit quand il change.
  group?: (row: T) => string
}) {
  if (rows.length === 0 && empty) return <>{empty}</>
  return (
    <div className="ui-table-wrap">
      {sort && <SortPicker columns={columns} sort={sort} />}
      <table className="ui-table">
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
                {column.actions || column.hideLabel ? (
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
          {rows.map((row, index) => {
            const more = detail?.(row)
            const heading = group?.(row)
            return (
              <Fragment key={rowKey(row)}>
                {heading !== undefined && (index === 0 || heading !== group?.(rows[index - 1])) && (
                  <tr className="ui-table-group">
                    <th scope="rowgroup" colSpan={columns.length}>
                      {heading}
                    </th>
                  </tr>
                )}
                <tr {...rowProps?.(row)} className={rowClass?.(row)}>
                  {columns.map((column, index) => (
                    <td key={column.key} {...cellProps(column, index)}>
                      {column.render(row)}
                    </td>
                  ))}
                </tr>
                {more && (
                  <tr className="ui-table-more">
                    <td colSpan={columns.length}>{more}</td>
                  </tr>
                )}
              </Fragment>
            )
          })}
        </tbody>
        {totals && (
          <tfoot>
            <tr>
              {columns.map((column, index) => (
                <td key={column.key} {...cellProps(column, index)}>
                  {index === 0 ? totals.label : totals.values[column.key]}
                </td>
              ))}
            </tr>
          </tfoot>
        )}
      </table>
    </div>
  )
}

function cellProps<T>(column: Column<T>, index: number) {
  const place = column.mobile ?? (column.actions ? 'actions' : index === 0 ? 'title' : 'line')
  return {
    className: [column.align === 'right' && 'is-num', `is-${place}`].filter(Boolean).join(' '),
    // Écrit devant la valeur sur téléphone, où l'en-tête n'est plus là.
    'data-label': place === 'line' || place === 'aside' ? column.label : undefined,
  }
}

// Le tri sur téléphone : la colonne dans une liste, le sens dans un bouton.
function SortPicker<T>({ columns, sort }: { columns: Column<T>[]; sort: TableSort }) {
  const next = sort.direction === 'asc' ? 'desc' : 'asc'
  return (
    <div className="ui-table-sort">
      <SearchableSelect
        label="Trier par"
        options={columns.filter((column) => column.sortKey).map((column) => ({ value: column.sortKey as string, label: column.label }))}
        value={sort.key}
        onChange={(key) => key !== sort.key && router.visit(sort.hrefFor(key, 'asc'), keep)}
      />
      <Link className="ui-btn" href={sort.hrefFor(sort.key, next)} aria-label={`Tri ${sort.direction === 'asc' ? 'croissant' : 'décroissant'}, inverser`} preserveState preserveScroll>
        {sort.direction === 'asc' ? 'Croissant' : 'Décroissant'}
        <SortArrow active direction={sort.direction} />
      </Link>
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
      <SortArrow active={active} direction={sort.direction} />
    </Link>
  )
}

function SortArrow({ active, direction }: { active: boolean; direction: 'asc' | 'desc' }) {
  return (
    <svg viewBox="0 0 12 12" width="11" height="11" aria-hidden="true">
      {active ? (
        <path d={direction === 'asc' ? 'M2.5 7.5 6 4l3.5 3.5' : 'M2.5 4.5 6 8l3.5-3.5'} fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" />
      ) : (
        <path d="M3 4.5 6 2l3 2.5M3 7.5 6 10l3-2.5" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round" />
      )}
    </svg>
  )
}
