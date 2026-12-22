// Un journal (Michael, 2026-12-22) : ses écritures dans l'ordre des dates,
// ligne par ligne, par mois et avec une recherche. Rendu par
// `Finance::JournalsController#show`.
import { Head, Link } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import {
  Card,
  Code,
  Empty,
  FilterBar,
  Money,
  PageHeader,
  Pagination,
  SearchFilter,
  Segmented,
  Table,
  type Column,
  type Segment,
} from '../../../components/ui'

export type EntryLine = {
  id: number
  accountCode: string
  accountName: string
  thirdParty: string | null
  label: string | null
  debitCents: number
  creditCents: number
}

export type Entry = { id: number; dateLabel: string; reference: string; label: string; url: string; lines: EntryLine[] }

export type Props = {
  guide: GuideProps
  years: Segment[]
  entityName: string | null
  yearLabel: string | null
  label: string
  months: Segment[]
  query: string
  entries: Entry[]
  totalCount: number
  totalCents: number
  page: number
  pages: number
  perPage: number
  indexUrl: string
}

// Une ligne d'écriture ; la première porte la date et la pièce, comme dans un
// journal imprimé.
type Row = EntryLine & { entry: Entry; first: boolean; last: boolean }

function pageHref(page: number) {
  const params = new URLSearchParams(window.location.search)
  params.set('page', String(page))
  return `${window.location.pathname}?${params.toString()}`
}

export default function Show({ guide, years, entityName, yearLabel, label, months, query, entries, totalCount, totalCents, page, pages, perPage, indexUrl }: Props) {
  const rows: Row[] = entries.flatMap((entry) => entry.lines.map((line, index) => ({ ...line, entry, first: index === 0, last: index === entry.lines.length - 1 })))
  const columns: Column<Row>[] = [
    { key: 'date', label: 'Date', mobile: 'line', render: (r) => (r.first ? r.entry.dateLabel : null) },
    {
      key: 'entry',
      label: 'Écriture',
      mobile: 'bare',
      render: (r) =>
        r.first ? (
          <>
            <Link href={r.entry.url}>{r.entry.reference}</Link>
            <div className="ui-small ui-muted">{r.entry.label}</div>
          </>
        ) : null,
    },
    {
      key: 'account',
      label: 'Compte',
      mobile: 'title',
      render: (r) => (
        <>
          <Code>{r.accountCode}</Code> {r.accountName}
          {(r.thirdParty || r.label) && <div className="ui-small ui-muted">{[r.thirdParty, r.label].filter(Boolean).join(' · ')}</div>}
        </>
      ),
    },
    { key: 'debit', label: 'Débit', align: 'right', render: (r) => (r.debitCents > 0 ? <Money cents={r.debitCents} /> : null) },
    { key: 'credit', label: 'Crédit', align: 'right', render: (r) => (r.creditCents > 0 ? <Money cents={r.creditCents} /> : null) },
  ]
  const count = totalCount === 1 ? '1 écriture' : `${totalCount} écritures`

  return (
    <>
      <Head title={label} />
      <PageHeader
        dense
        title={label}
        crumbs={[{ label: 'Journaux', href: indexUrl }, { label }]}
        phrase={`${entityName ?? ''} · exercice ${yearLabel ?? ''}`}
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <FilterBar>
          <SearchFilter value={query} label="Chercher dans ce journal" placeholder="Libellé, tiers, compte, numéro…" />
          <Segmented label="Exercice" items={years} />
        </FilterBar>
        <Segmented label="Mois" items={months} />
        <Card title={count} sub={query ? `Pour « ${query} »` : undefined}>
          <div className="ui-stack">
            <Table
              columns={columns}
              rows={rows}
              rowKey={(r) => r.id}
              rowClass={(r) => (r.last ? 'is-entry-end' : 'is-entry')}
              totals={{ label: `Total, ${count}`, values: { debit: <Money cents={totalCents} />, credit: <Money cents={totalCents} /> } }}
              empty={<Empty title="Aucune écriture">Rien ne correspond à ce mois et à cette recherche.</Empty>}
            />
            <Pagination page={page} pages={pages} hrefFor={pageHref} total={totalCount} perPage={perPage} />
          </div>
        </Card>
      </div>
    </>
  )
}
