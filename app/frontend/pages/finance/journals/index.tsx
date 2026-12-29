// Comptabilité › Livres › Journaux (Michael, 2026-12-22) : les journaux d'une
// structure pour un exercice, un par compte de banque et de caisse. Rendu par
// `Finance::JournalsController#index`.
import { Head, Link } from '@inertiajs/react'

import { Amount, parts } from '../../../components/finance/Amount'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Card, Empty, Money, Notice, PageHeader, Segmented, Table, type Column, type Segment } from '../../../components/ui'

export type JournalRow = { key: string; label: string; count: number; totalCents: number; lastLabel: string; url: string }
export type Missing = { label: string; numbers: number[]; more: number }

export type Props = {
  guide: GuideProps
  entities: Segment[]
  years: Segment[]
  entityName: string | null
  yearLabel: string | null
  journals: JournalRow[]
  totalCents: number
  totalCount: number
  missing: Missing[]
}

export default function Index({ guide, entities, years, entityName, yearLabel, journals, totalCents, totalCount, missing }: Props) {
  const columns: Column<JournalRow>[] = [
    { key: 'label', label: 'Journal', mobile: 'title', render: (j) => <Link href={j.url}>{j.label}</Link> },
    { key: 'last', label: 'Dernière écriture', render: (j) => j.lastLabel },
    { key: 'count', label: 'Écritures', align: 'right', render: (j) => j.count },
    { key: 'total', label: 'Débit = crédit', align: 'right', mobile: 'aside', render: (j) => <Link href={j.url} title="Voir les écritures"><Money cents={j.totalCents} /></Link> },
  ]

  return (
    <>
      <Head title="Journaux" />
      <PageHeader dense title="Journaux" phrase="Toutes les écritures d’un exercice, rangées par nature et par date." />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <div style={{ display: 'flex', gap: 12, flexWrap: 'wrap' }}>
          <Segmented label="Structure" items={entities} />
          {years.length > 0 && <Segmented label="Exercice" items={years} />}
        </div>
        {missing.length > 0 && (
          <Notice tone="todo" title="Des numéros manquent dans la numérotation">
            {missing.map((m) => (
              <div key={m.label}>{`${m.label} : n° ${m.numbers.join(', ')}${m.more > 0 ? ` et ${m.more} autres` : ''}`}</div>
            ))}
          </Notice>
        )}
        <Card title={yearLabel ? `Exercice ${yearLabel}` : 'Exercice'} sub={entityName}>
          <Table
            columns={columns}
            rows={journals}
            rowKey={(j) => j.key}
            totals={{ label: 'Tous les journaux', values: { count: totalCount, total: <Amount cents={totalCents} detail={parts('Tous les journaux', journals.map((j) => [j.label, j.totalCents, { href: j.url }]), 'Total débit, égal au total crédit')} /> } }}
            empty={<Empty title="Aucune écriture">Rien n’est encore passé au grand livre pour cette structure et cet exercice.</Empty>}
          />
        </Card>
      </div>
    </>
  )
}
