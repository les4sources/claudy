import type { ReactNode } from 'react'

import { Icon } from './Icon'

export type Crumb = { label: string; href?: string }

// En-tête d'écran de la nouvelle interface (`header.ui-phead` des vues v2) :
// fil d'Ariane, surtitre, titre, lien « Voir la procédure » (la page du Guide
// rattachée à l'écran), une phrase qui dit l'essentiel, puis les actions.
// Remplace `layouts/components/page_header` (249 écrans Slim).
export function PageHeader({
  over,
  title,
  phrase,
  actions,
  crumbs,
  procedure,
}: {
  over?: string
  title: string
  phrase?: ReactNode
  actions?: ReactNode
  crumbs?: Crumb[]
  procedure?: { href: string; title?: string }
}) {
  return (
    <header className="ui-phead">
      <div className="ui-phead-t">
        {crumbs && crumbs.length > 0 && (
          <nav aria-label="Fil d’Ariane">
            <ol className="ui-crumbs">
              {crumbs.map((crumb, index) => (
                <li key={`${crumb.label}-${index}`}>
                  {crumb.href ? <a href={crumb.href}>{crumb.label}</a> : <span aria-current="page">{crumb.label}</span>}
                </li>
              ))}
            </ol>
          </nav>
        )}
        {over && <p className="ui-over">{over}</p>}
        <div className="ui-title-row">
          <h1 className="ui-h1">{title}</h1>
          {procedure && (
            <a className="ui-procedure" href={procedure.href} title={procedure.title ? `Le Guide : ${procedure.title}` : undefined}>
              <Icon name="guide" size={15} />
              Voir la procédure
            </a>
          )}
        </div>
        {phrase && <p className="ui-phrase">{phrase}</p>}
      </div>
      {actions && <div className="ui-actions">{actions}</div>}
    </header>
  )
}
