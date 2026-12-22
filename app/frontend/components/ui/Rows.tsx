import type { ReactNode } from 'react'

import { Bay } from './Bay'
import { familyOf } from './family'
import { Icon } from './Icon'
import type { IconName } from './glyphs'

// Liste de lignes (`.ui-rows` / `.ui-row`) : pictogramme aligné en haut, titre,
// sous-lignes puis statut dessous (`status`) ; à droite (`aside`), un montant,
// un bouton ou un menu, jamais un statut. Le pictogramme prend la teinte de sa
// famille (séjour, table, activité, argent : `family.ts`).
export function Rows({ children }: { children: ReactNode }) {
  return <div className="ui-rows">{children}</div>
}

export function Row({
  icon,
  title,
  href,
  sub = [],
  status,
  aside,
}: {
  icon: IconName
  title: string
  href?: string
  sub?: ReactNode[]
  status?: ReactNode
  aside?: ReactNode
}) {
  const family = familyOf(icon)
  return (
    <div className="ui-row">
      <span className={`ui-row-ico${family ? ` ui-fam-${family}` : ''}`}>
        <Icon name={icon} size={16} />
      </span>
      <span className="ui-row-m">
        {href ? (
          <a className="ui-row-t" href={href}>
            {title}
          </a>
        ) : (
          <span className="ui-row-t">{title}</span>
        )}
        {sub.filter(Boolean).map((line, index) => (
          <span className="ui-row-s" key={index}>
            {line}
          </span>
        ))}
        {status}
      </span>
      {aside}
    </div>
  )
}

// Rien à montrer : une phrase, jamais un tableau vide. Forme courte (une
// ligne, dans une carte) ou pleine (`title` : la fenêtre éteinte, titre, phrase
// et l'action qui fait sortir du vide).
export function Empty({
  children,
  title,
  action,
}: {
  children: ReactNode
  title?: string
  action?: ReactNode
}) {
  if (!title) return <p className="ui-empty">{children}</p>
  return (
    <div className="ui-empty-full">
      <Bay />
      <div className="ui-empty-c">
        <p className="ui-empty-t">{title}</p>
        <p className="ui-empty-p">{children}</p>
        {action && <div className="ui-empty-a">{action}</div>}
      </div>
    </div>
  )
}
