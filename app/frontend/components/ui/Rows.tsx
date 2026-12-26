import type { AnchorHTMLAttributes, ReactNode } from 'react'

import { Bay } from './Bay'
import { familyOf } from './family'
import { Icon } from './Icon'
import type { IconName } from './glyphs'

// Liste de lignes (`.ui-rows` / `.ui-row`) : pictogramme aligné en haut, titre,
// sous-lignes puis statut dessous (`status`) ; à droite (`aside`), un montant,
// un bouton ou un menu, jamais un statut. Le pictogramme prend la teinte de sa
// famille (séjour, table, activité, argent : `family.ts`).
//
// Devant la ligne : le pictogramme, et au besoin une heure (`time`, avec ce
// qu'elle dit dessous) ou une personne (`lead`, un avatar) à sa place. `whole` :
// toute la ligne est le lien, avec un chevron (une file de choses à ouvrir) ;
// pas de bouton dedans. `link` : des attributs de plus sur le lien (`tel:`, la
// modale d'un séjour).
export function Rows({ children }: { children: ReactNode }) {
  return <div className="ui-rows">{children}</div>
}

export function Row({
  icon,
  lead,
  time,
  title,
  href,
  whole = false,
  link,
  sub = [],
  status,
  aside,
}: {
  icon?: IconName
  lead?: ReactNode
  time?: { at: ReactNode; note?: string }
  title: string
  href?: string | null
  whole?: boolean
  link?: AnchorHTMLAttributes<HTMLAnchorElement>
  sub?: ReactNode[]
  status?: ReactNode
  aside?: ReactNode
}) {
  const family = icon && familyOf(icon)
  const body = (
    <>
      {time && (
        <span className="ui-time">
          {time.at}
          {time.note && <small>{time.note}</small>}
        </span>
      )}
      {lead}
      {icon && (
        <span className={`ui-row-ico${family ? ` ui-fam-${family}` : ''}${time ? ' ui-only-d' : ''}`}>
          <Icon name={icon} size={16} />
        </span>
      )}
      <span className="ui-row-m">
        {href && !whole ? (
          <a className="ui-row-t" href={href} {...link}>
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
    </>
  )
  if (href && whole) {
    return (
      <a className="ui-row" href={href} {...link}>
        {body}
        <Icon name="right" size={16} />
      </a>
    )
  }
  return <div className="ui-row">{body}</div>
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
