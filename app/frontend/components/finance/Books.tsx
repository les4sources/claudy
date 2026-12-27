// Ce que partagent le grand livre, la balance et les états sur une période : la
// structure, les dates, et l'export Excel de ce qui est à l'écran.
import type { ReactNode } from 'react'

import { Button, DateField, Notice, Segmented, type Segment } from '../ui'
import { FilterForm } from './FilterForm'

export type Period = { from: string; to: string }

export type BooksScope = {
  entities: Segment[]
  period: Period & { fromLabel: string; toLabel: string }
  export: { state: 'ready' | 'straddle' | 'no_entity'; entityName: string | null; links: { label: string; href: string }[] }
}

export function PeriodForm({
  period,
  extra = {},
  compact = true,
  children,
}: {
  period: Period
  extra?: Record<string, string>
  compact?: boolean
  children?: (draft: Record<string, string>, set: (name: string) => (value: string) => void) => ReactNode
}) {
  const values = { ...extra, from: period.from, to: period.to }
  return (
    // La clé suit l'adresse : une autre structure, un autre compte, d'autres champs.
    <FilterForm key={Object.values(values).join('|')} label="Choisir la période" submitLabel="Afficher" compact={compact} values={values}>
      {(draft, set) => (
        <>
          {children?.(draft, set)}
          <DateField label="Du" value={draft.from} onChange={(event) => set('from')(event.target.value)} />
          <DateField label="Au" value={draft.to} onChange={(event) => set('to')(event.target.value)} />
        </>
      )}
    </FilterForm>
  )
}

export function EntityFilter({ entities }: { entities: Segment[] }) {
  return (
    <div className="ui-bk-tags">
      <Segmented label="Structure" items={entities} />
    </div>
  )
}

// Les boutons d'export, dans l'en-tête.
export function ExportButtons({ scope }: { scope: BooksScope }) {
  return scope.export.links.map((link) => (
    <Button key={link.href} href={link.href} icon="download">
      {link.label}
    </Button>
  ))
}

// Ce que contient le fichier, ou ce qui empêche de l'écrire.
export function ExportNote({ scope }: { scope: BooksScope }) {
  if (scope.export.state === 'straddle') {
    return (
      <Notice tone="todo" title="Cette période touche deux exercices">
        L’à-nouveau du second s’ajoute aux soldes du premier. Resserre-la sur un seul exercice pour des soldes justes et pour exporter.
      </Notice>
    )
  }
  return (
    <p className="ui-hint">
      {scope.export.state === 'ready'
        ? `Export Excel : ${scope.export.entityName}, du ${scope.period.fromLabel} au ${scope.period.toLabel}.`
        : 'Choisis une structure pour exporter en Excel.'}
    </p>
  )
}
