import type { ReactNode } from 'react'

import { Icon } from './Icon'
import type { IconName } from './glyphs'

// Liste de lignes (`.ui-rows` / `.ui-row`) : pictogramme, titre, sous-lignes,
// montant ou statut à droite.
export function Rows({ children }: { children: ReactNode }) {
  return <div className="ui-rows">{children}</div>
}

export function Row({
  icon,
  title,
  href,
  sub = [],
  aside,
}: {
  icon: IconName
  title: string
  href?: string
  sub?: string[]
  aside?: ReactNode
}) {
  return (
    <div className="ui-row">
      <span className="ui-row-ico">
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
        {sub.filter(Boolean).map((line) => (
          <span className="ui-row-s" key={line}>
            {line}
          </span>
        ))}
      </span>
      {aside}
    </div>
  )
}

// Rien à montrer : une phrase, jamais un tableau vide.
export function Empty({ children }: { children: ReactNode }) {
  return <p className="ui-empty">{children}</p>
}
