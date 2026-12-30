// Une écriture lue en entier : ses lignes, la pièce d'où elle vient, ce qui l'a
// contre-passée. La même sur sa page et dans la fenêtre du grand livre.
import { Link } from '@inertiajs/react'
import type { ReactNode } from 'react'

import { DocumentViewer } from './DocumentViewer'
import { Card, Code, Facts, Money, Notice, Table, type Column } from '../ui'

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

export type EntryLink = { id: number; reference: string; dateLabel: string; url: string }

// La facture d'avant Claudy, rangée dans Documents. `viewer` vide : elle se télécharge.
export type EntryDocument = { id: number; name: string; url: string; viewer: 'pdf' | 'image' | null; rawUrl: string | null }

export type Entry = {
  id: number
  url: string
  reference: string
  label: string
  entity: string
  journal: string
  journalUrl: string
  dateLabel: string
  fiscalYear: string
  locked: boolean
  postedLabel: string
  author: string | null
  totalCents: number
  origin: { label: string; url: string | null }
  documents: EntryDocument[]
  reversal: EntryLink | null
  reversalOf: EntryLink | null
  lines: EntryLine[]
}

// `onOpen` : dans une fenêtre, l'écriture liée s'ouvre à la place de celle-ci.
export function EntryDetails({ entry, highlight, onOpen }: { entry: Entry; highlight?: number; onOpen?: (entryId: number) => void }) {
  return (
    <>
      {entry.reversal && (
        <Notice tone="info">
          Contre-passée le {entry.reversal.dateLabel} par <EntryRef link={entry.reversal} onOpen={onOpen} /> : les deux s’annulent.
        </Notice>
      )}
      {entry.reversalOf && (
        <Notice tone="info">
          Elle annule <EntryRef link={entry.reversalOf} onOpen={onOpen} /> du {entry.reversalOf.dateLabel}.
        </Notice>
      )}
      <Card title="Ses lignes">
        <Table
          columns={COLUMNS}
          rows={entry.lines}
          rowKey={(l) => l.id}
          rowClass={(l) => (l.id === highlight ? 'is-here' : undefined)}
          totals={{ label: 'Total', values: { debit: <Money cents={entry.totalCents} />, credit: <Money cents={entry.totalCents} /> } }}
        />
      </Card>
      {entry.documents.map((document) => (
        <Card key={document.id} title="La facture" sub={<Link href={document.url}>{document.name}</Link>}>
          {document.viewer ? (
            <DocumentViewer url={document.rawUrl} viewer={document.viewer} name={document.name} short />
          ) : (
            <p className="ui-muted">Pas d’aperçu pour ce type de fichier : ouvre-le pour le télécharger.</p>
          )}
        </Card>
      ))}
      <Card title="D’où elle vient">
        <Facts
          items={[
            { label: 'Pièce d’origine', value: entry.origin.url ? <a href={entry.origin.url}>{entry.origin.label}</a> : entry.origin.label },
            { label: 'Structure', value: entry.entity },
            { label: 'Journal', value: <Link href={entry.journalUrl}>{entry.journal}</Link> },
            { label: 'Exercice', value: `${entry.fiscalYear}${entry.locked ? ' (clôturé)' : ''}` },
            { label: 'Passée le', value: entry.author ? `${entry.postedLabel}, par ${entry.author}` : entry.postedLabel },
          ]}
        />
      </Card>
    </>
  )
}

function EntryRef({ link, onOpen }: { link: EntryLink; onOpen?: (entryId: number) => void }) {
  if (onOpen) return <OpenHere href={link.url} onOpen={() => onOpen(link.id)}>{link.reference}</OpenHere>
  return <Link href={link.url}>{link.reference}</Link>
}

// Un lien qui ouvre une fenêtre ici ; ⌘-clic ouvre toujours la page à part.
export function OpenHere({ href, onOpen, children }: { href: string; onOpen: () => void; children: ReactNode }) {
  return (
    <a
      href={href}
      onClick={(event) => {
        if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return
        event.preventDefault()
        onOpen()
      }}
    >
      {children}
    </a>
  )
}

const COLUMNS: Column<EntryLine>[] = [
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
