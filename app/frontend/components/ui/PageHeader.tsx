import type { ReactNode } from 'react'

// En-tête d'écran de la nouvelle interface (`header.ui-phead` des vues v2) :
// surtitre, titre, une phrase qui dit l'essentiel, puis les actions.
export function PageHeader({
  over,
  title,
  phrase,
  actions,
}: {
  over?: string
  title: string
  phrase?: ReactNode
  actions?: ReactNode
}) {
  return (
    <header className="ui-phead">
      <div className="ui-phead-t">
        {over && <p className="ui-over">{over}</p>}
        <h1 className="ui-h1">{title}</h1>
        {phrase && <p className="ui-phrase">{phrase}</p>}
      </div>
      {actions && <div className="ui-actions">{actions}</div>}
    </header>
  )
}
