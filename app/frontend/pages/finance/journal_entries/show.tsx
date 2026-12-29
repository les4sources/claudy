// La fiche d'une écriture (Michael, 2026-12-22) : ses lignes, la pièce d'où
// elle vient, ce qui l'a contre-passée. Lecture seule. Rendu par
// `Finance::JournalEntriesController#show`.
import { Head } from '@inertiajs/react'

import { EntryDetails, type Entry } from '../../../components/finance/EntryDetails'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Button, PageHeader, Status } from '../../../components/ui'

export type Props = {
  guide: GuideProps
  entry: Entry
  journalsUrl: string
  previousUrl: string | null
  nextUrl: string | null
}

export default function Show({ guide, entry, journalsUrl, previousUrl, nextUrl }: Props) {
  return (
    <>
      <Head title={entry.reference} />
      <PageHeader
        dense
        title={entry.reference}
        crumbs={[{ label: 'Journaux', href: journalsUrl }, { label: entry.journal, href: entry.journalUrl }, { label: entry.reference }]}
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
        <EntryDetails entry={entry} />
      </div>
    </>
  )
}
