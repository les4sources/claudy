// L'en-tête commun aux écrans de la TVA (déclarations, listing clients) :
// titre, aide sur une ligne, onglets, structure et année.
import type { ReactNode } from 'react'

import { Empty, PageHeader, Segmented, Tabs, type Segment, type Tab } from '../ui'
import { PageGuide, type GuideProps } from './PageGuide'

export type VatScope = {
  guide: GuideProps
  entities: Segment[]
  years: Segment[]
  tabs: Tab[]
  entityName: string | null
  settingsUrl: string
}

export function VatHeader({ scope, title, crumbs, phrase, actions }: { scope: VatScope; title: string; crumbs?: { label: string; href?: string }[]; phrase: string; actions?: ReactNode }) {
  return (
    <>
      <PageHeader dense title={title} crumbs={crumbs} phrase={phrase} actions={actions} />
      <PageGuide guide={scope.guide} />
    </>
  )
}

export function VatFilters({ scope }: { scope: VatScope }) {
  return (
    <>
      <Tabs label="TVA" items={scope.tabs} />
      <div style={{ display: 'flex', gap: 12, flexWrap: 'wrap' }}>
        {scope.entities.length > 1 && <Segmented label="Structure" items={scope.entities} />}
        <Segmented label="Année" items={scope.years} />
      </div>
    </>
  )
}

export function NoVatEntity({ settingsUrl }: { settingsUrl: string }) {
  return (
    <Empty title="Aucune structure assujettie à la TVA">
      Le régime TVA se règle sur la fiche de chaque structure, dans <a href={settingsUrl}>Paramètres › Entités juridiques</a>.
    </Empty>
  )
}
