import type { ReactNode } from 'react'

import { familyOf } from './family'
import { Icon } from './Icon'
import type { IconName } from './glyphs'

export type Trend = { direction: 'up' | 'down' | 'flat'; text: string; good?: boolean }

// Chiffres clés : des tuiles côte à côte (un chiffre en Averia, son libellé,
// une précision), avec au besoin une tendance. La flèche dit le SENS, le
// ton dit si c'est une bonne nouvelle (`good`) : plus de réservations, c'est
// bien ; plus de factures en retard, non.
// Remplace `site_stats/kpi`, `ui-acc-stat`, `ui-adm-figs`, `ui-mo`.
export function Stats({ children, label }: { children: ReactNode; label?: string }) {
  return (
    <div className="ui-stats" role="group" aria-label={label}>
      {children}
    </div>
  )
}

export function Stat({
  label,
  value,
  sub,
  icon,
  swatch,
  trend,
  href,
  current = false,
}: {
  label: string
  value: ReactNode
  sub?: ReactNode
  icon?: IconName
  // La couleur de ce chiffre dans le graphique du même écran.
  swatch?: string
  trend?: Trend
  href?: string
  // La tuile filtre la liste dessous, et c'est elle qu'on regarde.
  current?: boolean
}) {
  const family = icon && familyOf(icon)
  const body = (
    <>
      <span className="ui-stat-l">
        {swatch && <span className="ui-swatch" style={{ background: swatch }} aria-hidden="true" />}
        {icon && (
          <span className={`ui-stat-i${family ? ` ui-fam-${family}` : ''}`}>
            <Icon name={icon} size={15} />
          </span>
        )}
        {label}
      </span>
      <span className="ui-stat-v">{value}</span>
      {trend && (
        <span className={`ui-trend is-${trend.direction} ${trend.good === false ? 'is-bad' : trend.good ? 'is-good' : ''}`}>
          <TrendArrow direction={trend.direction} />
          {trend.text}
        </span>
      )}
      {sub && <span className="ui-stat-s">{sub}</span>}
    </>
  )
  return href ? (
    <a className="ui-stat is-link" href={href} aria-current={current || undefined}>
      {body}
    </a>
  ) : (
    <div className="ui-stat">{body}</div>
  )
}

function TrendArrow({ direction }: { direction: Trend['direction'] }) {
  const d = direction === 'up' ? 'M6 10V2M2.5 5.5 6 2l3.5 3.5' : direction === 'down' ? 'M6 2v8M2.5 6.5 6 10l3.5-3.5' : 'M2 6h8'
  return (
    <svg viewBox="0 0 12 12" width="12" height="12" aria-hidden="true">
      <path d={d} fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" />
    </svg>
  )
}
