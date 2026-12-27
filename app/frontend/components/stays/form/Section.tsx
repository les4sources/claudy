// Une partie de la composition, repliée tant qu'elle est vide (Michael,
// 2026-08-20) : on arrive sur un formulaire court et on ouvre ce dont on a
// besoin. Déjà remplie, elle s'ouvre d'office, et dit d'une ligne ce qu'elle contient.
import { useState, type ReactNode } from 'react'

import { Icon, type IconName } from '../../ui'

export function Section({ icon, title, summary, failed = false, children }: { icon: IconName; title: string; summary: string; failed?: boolean; children: ReactNode }) {
  const [filled] = useState(summary !== '')
  return (
    <details className="ui-sf-sec" open={filled || failed}>
      <summary>
        <Icon name={icon} size={20} />
        <span className="ui-sf-sec-t">{title}</span>
        <span className={summary ? 'ui-sf-sec-s' : 'ui-sf-sec-s is-empty'}>{summary || 'Ajouter'}</span>
        <Icon name="down" size={16} />
      </summary>
      <div className="ui-form">{children}</div>
    </details>
  )
}

// Une grille : une colonne par nuit ou par jour, une ligne par choix.
export type Column = { key: string; title: string; date: string; note?: string }
export type Row = { key: string; head: ReactNode; cell: (index: number) => ReactNode }

export function Grid({ label, columns, rows }: { label: string; columns: Column[]; rows: Row[] }) {
  return (
    <div className="ui-kt-grid ui-sf-grid" role="group" aria-label={label} tabIndex={0}>
      <table>
        <thead>
          <tr>
            <td />
            {columns.map((column) => (
              <th key={column.key} scope="col">
                <b>{column.title}</b>
                {column.date}
                {column.note && <small>{column.note}</small>}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {rows.map((row) => (
            <tr key={row.key}>
              <th scope="row">{row.head}</th>
              {columns.map((column, index) => (
                <td key={column.key}>{row.cell(index)}</td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}

export const NoDates = ({ what }: { what: string }) => <p className="ui-hint">Choisis d’abord les dates du séjour pour composer {what}.</p>

export type SetValues = (values: string[]) => void
