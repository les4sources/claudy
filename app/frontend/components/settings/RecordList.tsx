// Une liste de Paramètres : son en-tête, « Nouveau… » et son tableau.
import { Head } from '@inertiajs/react'
import type { ReactNode } from 'react'

import { Button, Empty, PageHeader, Table, type Column, type Crumb } from '../ui'

export function RecordList<T extends { id: number }>({
  title,
  crumbs,
  phrase,
  newLabel,
  newUrl,
  rows,
  columns,
  empty,
  actions,
  filters,
  children,
}: {
  title: string
  crumbs?: Crumb[]
  phrase: ReactNode
  // Sans eux, la liste ne s'allonge pas d'ici.
  newLabel?: string
  newUrl?: string
  rows: T[]
  columns: Column<T>[]
  empty: string
  // À côté de « Nouveau… ».
  actions?: ReactNode
  // Au-dessus du tableau.
  filters?: ReactNode
  children?: ReactNode
}) {
  return (
    <>
      <Head title={title} />
      <PageHeader
        crumbs={crumbs}
        title={title}
        phrase={phrase}
        actions={
          <>
            {actions}
            {newUrl && (
              <Button variant="primary" icon="plus" href={newUrl}>
                {newLabel}
              </Button>
            )}
          </>
        }
      />
      {filters && <div className="ui-list-filters">{filters}</div>}
      <div className="ui-stack">
        <section className="ui-card ui-list-card" aria-label={title}>
          <Table caption={title} rows={rows} rowKey={(row) => row.id} columns={columns} empty={<Empty>{empty}</Empty>} />
        </section>
        {children}
      </div>
    </>
  )
}

// Le nom, en lien vers sa fiche, avec sa vignette quand il en a une.
export function RecordName({ name, url, photoUrl }: { name: string; url: string; photoUrl?: string | null }) {
  return (
    <span className="ui-set-name">
      {photoUrl && <img src={photoUrl} alt="" />}
      <a href={url}>{name}</a>
    </span>
  )
}
