// La fiche d'une écriture (Michael, 2026-12-22) : ses lignes, la pièce d'où
// elle vient, ce qui l'a contre-passée. Lecture seule. Rendu par
// `Finance::JournalEntriesController#show`.
import { Head, Link } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Button, Card, Code, Facts, Money, Notice, PageHeader, Status, Table, type Column } from '../../../components/ui'

export type EntryLine = {
  id: number
  accountCode: string
  accountName: string
  ledgerUrl: string
  label: string | null
  thirdParty: string | null
  team: string | null
  analytic: string | null
  lettering: string | null
  debitCents: number
  creditCents: number
}

export type EntryLink = { reference: string; dateLabel: string; url: string }

export type Props = {
  guide: GuideProps
  entry: {
    reference: string
    label: string
    entity: string
    journal: string
    dateLabel: string
    fiscalYear: string
    locked: boolean
    postedLabel: string
    author: string | null
    totalCents: number
    origin: { label: string; url: string | null }
    reversal: EntryLink | null
    reversalOf: EntryLink | null
    lines: EntryLine[]
  }
  journalUrl: string
  journalsUrl: string
  previousUrl: string | null
  nextUrl: string | null
}

export default function Show({ guide, entry, journalUrl, journalsUrl, previousUrl, nextUrl }: Props) {
  const columns: Column<EntryLine>[] = [
    {
      key: 'account',
      label: 'Compte',
      mobile: 'title',
      render: (l) => (
        <>
          <a href={l.ledgerUrl}>
            <Code>{l.accountCode}</Code> {l.accountName}
          </a>
          {l.label && <div className="ui-small ui-muted">{l.label}</div>}
        </>
      ),
    },
    { key: 'thirdParty', label: 'Tiers', render: (l) => l.thirdParty ?? '—' },
    { key: 'team', label: 'Pôle', render: (l) => l.team ?? l.analytic ?? '—' },
    { key: 'lettering', label: 'Lettrage', render: (l) => (l.lettering ? <Code>{l.lettering}</Code> : '—') },
    { key: 'debit', label: 'Débit', align: 'right', render: (l) => (l.debitCents > 0 ? <Money cents={l.debitCents} /> : null) },
    { key: 'credit', label: 'Crédit', align: 'right', render: (l) => (l.creditCents > 0 ? <Money cents={l.creditCents} /> : null) },
  ]

  return (
    <>
      <Head title={entry.reference} />
      <PageHeader
        dense
        title={entry.reference}
        crumbs={[{ label: 'Journaux', href: journalsUrl }, { label: entry.journal, href: journalUrl }, { label: entry.reference }]}
        tags={entry.reversal ? <Status kind="off" label="Contre-passée" /> : entry.reversalOf ? <Status kind="pre" label="Contre-passation" /> : undefined}
        phrase={`${entry.label} · ${entry.dateLabel}`}
        actions={
          <>
            <Button small icon="left" href={previousUrl ?? undefined} disabled={!previousUrl}>
              Précédente
            </Button>
            <Button small href={nextUrl ?? undefined} disabled={!nextUrl}>
              Suivante
            </Button>
          </>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {entry.reversal && (
          <Notice tone="info">
            Contre-passée le {entry.reversal.dateLabel} par <Link href={entry.reversal.url}>{entry.reversal.reference}</Link> : les deux s’annulent.
          </Notice>
        )}
        {entry.reversalOf && (
          <Notice tone="info">
            Elle annule <Link href={entry.reversalOf.url}>{entry.reversalOf.reference}</Link> du {entry.reversalOf.dateLabel}.
          </Notice>
        )}
        <Card title="Ses lignes">
          <Table
            columns={columns}
            rows={entry.lines}
            rowKey={(l) => l.id}
            totals={{ label: 'Total', values: { debit: <Money cents={entry.totalCents} />, credit: <Money cents={entry.totalCents} /> } }}
          />
        </Card>
        <Card title="D’où elle vient">
          <Facts
            items={[
              { label: 'Pièce d’origine', value: entry.origin.url ? <a href={entry.origin.url}>{entry.origin.label}</a> : entry.origin.label },
              { label: 'Structure', value: entry.entity },
              { label: 'Journal', value: <Link href={journalUrl}>{entry.journal}</Link> },
              { label: 'Exercice', value: `${entry.fiscalYear}${entry.locked ? ' (clôturé)' : ''}` },
              { label: 'Passée le', value: entry.author ? `${entry.postedLabel}, par ${entry.author}` : entry.postedLabel },
            ]}
          />
        </Card>
      </div>
    </>
  )
}
