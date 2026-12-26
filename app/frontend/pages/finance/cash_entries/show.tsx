// LA FICHE d'une ligne de trésorerie : d'où elle vient, à quoi elle est
// affectée, son écriture, et tout ce qu'on peut encore en faire. C'est la page
// qu'on partage. Rendu par `Finance::CashEntriesController#show`.
import { Head, Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { CommentThread, type ThreadProps } from '../../../components/comments/CommentThread'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { AllocationForm } from '../../../components/finance/queue/AllocationForm'
import { SalesInvoiceChoice, type SalesInvoiceChoices } from '../../../components/finance/queue/SalesInvoiceChoice'
import { StayChoice } from '../../../components/finance/queue/StayChoice'
import type { Allocation, AllocationChoices, AllocationLine, StayChoices } from '../../../components/finance/queue/types'
import {
  ActionButton,
  Button,
  Card,
  Empty,
  Facts,
  Money,
  Notice,
  PageHeader,
  Stat,
  Stats,
  Status,
  Table,
  TextField,
  type Column,
  type StatusKind,
} from '../../../components/ui'
import { formatCents } from '../../../utils/money'
import { keep } from '../../../utils/visits'

type SheetAllocation = Allocation & { removeUrl: string }

export type Props = {
  guide: GuideProps
  entry: {
    id: number
    label: string
    account: string
    date: string
    valueDate: string | null
    counterparty: string | null
    iban: string | null
    communication: string | null
    amountCents: number
    allocatedCents: number
    remainingCents: number
    status: { kind: StatusKind; label: string }
    excludedReason: string | null
    // Ni comptabilisée ni exclue : elle s'affecte encore.
    open: boolean
    complete: boolean
    reallocatable: boolean
  }
  consignor: { name: string; report: { label: string; url: string } | null } | null
  journalEntry: { reference: string; url: string; ledgerUrl: string } | null
  allocations: SheetAllocation[]
  stays: StayChoices | null
  salesInvoices: SalesInvoiceChoices | null
  form: { choices: AllocationChoices; line: AllocationLine } | null
  thread: ThreadProps
  urls: { index: string; reallocate: string; unpost: string; post: string; exclude: string }
}

export default function Show({ guide, entry, consignor, journalEntry, allocations, stays, salesInvoices, form, thread, urls }: Props) {
  // Un geste change ce qui reste : les formulaires repartent de là.
  const version = `${entry.remainingCents}-${allocations.length}`
  return (
    <>
      <Head title={entry.label} />
      <PageHeader
        dense
        title={entry.label}
        tags={<Status {...entry.status} />}
        phrase={entry.excludedReason ?? undefined}
        actions={
          <Link className="ui-btn ui-btn-g" href={urls.index}>
            Toutes les lignes
          </Link>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <Stats label="La ligne">
          <Stat label="Date" value={entry.date} sub={[entry.account, entry.valueDate && `valeur le ${entry.valueDate}`].filter(Boolean).join(' · ')} />
          <Stat label="Montant" value={formatCents(entry.amountCents)} sub={entry.amountCents > 0 ? 'Entrée' : 'Sortie'} />
          <Stat label="Affecté" value={formatCents(entry.allocatedCents)} />
          <Stat label="Reste" value={formatCents(entry.remainingCents)} />
        </Stats>
        <Facts
          items={[
            { label: 'Contrepartie', value: entry.counterparty },
            { label: 'IBAN', value: entry.iban },
            { label: 'Communication', value: entry.communication && <span className="ui-bk-pre">{entry.communication}</span> },
          ]}
          missing="Rien"
        />
        {consignor && (
          <Notice title={`Virement pour l’artisan ${consignor.name}`}>
            {consignor.report ? <a href={consignor.report.url}>Voir son relevé de {consignor.report.label}</a> : 'Pas encore de relevé pour ce mois.'}
          </Notice>
        )}
        {journalEntry && (
          <Notice
            tone="ok"
            title="Comptabilisée"
            action={
              <ActionButton
                small
                variant="ghost"
                href={urls.unpost}
                confirm={{ title: 'Annuler la passation ?', text: 'L’écriture sera contre-passée, pas supprimée.', confirmLabel: 'Contre-passer' }}
              >
                Annuler la passation
              </ActionButton>
            }
          >
            Écriture <a href={journalEntry.url}>{journalEntry.reference}</a>, à <a href={journalEntry.ledgerUrl}>voir au grand livre</a>.
          </Notice>
        )}
        <Card title="Affectations">
          <Table
            caption="Les parts de la ligne"
            rows={allocations}
            rowKey={(allocation) => allocation.id}
            columns={journalEntry ? COLUMNS : [...COLUMNS, REMOVE]}
            empty={<Empty>Rien d’affecté pour l’instant.</Empty>}
          />
          {entry.reallocatable && (
            <div className="ui-bk-gestures">
              <Button small href={urls.reallocate}>
                Modifier la ventilation
              </Button>
            </div>
          )}
          {entry.open && entry.complete && (
            <div className="ui-bk-gestures">
              <ActionButton variant="primary" href={urls.post}>
                Comptabiliser cette ligne
              </ActionButton>
            </div>
          )}
        </Card>
        {stays && <StayChoice key={`stays-${version}`} stays={stays} />}
        {salesInvoices && <SalesInvoiceChoice key={`sales-${version}`} choices={salesInvoices} remainingCents={entry.remainingCents} />}
        {form && !entry.complete && (
          <Card title="Affecter le reste">
            <AllocationForm key={version} line={form.line} remainingCents={entry.remainingCents} choices={form.choices} />
          </Card>
        )}
        {entry.open && <ExcludeForm url={urls.exclude} />}
        <CommentThread thread={thread} />
      </div>
    </>
  )
}

const COLUMNS: Column<SheetAllocation>[] = [
  { key: 'account', label: 'Compte', render: (row) => <span className="ui-row-t">{row.account}</span> },
  { key: 'team', label: 'Pôle', render: (row) => row.team ?? 'Non affecté' },
  { key: 'entity', label: 'Entité', mobile: 'bare', render: (row) => row.entity },
  { key: 'amount', label: 'Montant', align: 'right', mobile: 'aside', render: (row) => <Money cents={row.amountCents} strong /> },
]

const REMOVE: Column<SheetAllocation> = {
  key: 'actions',
  label: 'Retirer',
  align: 'right',
  actions: true,
  render: (row) => (
    <ActionButton small variant="ghost" method="delete" href={row.removeUrl}>
      Retirer
    </ActionButton>
  ),
}

// Une ligne de trésorerie ne se supprime pas : elle s'exclut, avec un motif.
function ExcludeForm({ url }: { url: string }) {
  const form = useForm({ reason: '' })
  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.post(url, keep)
  }
  return (
    <Card title="Exclure cette ligne" sub="Une ligne de trésorerie ne se supprime pas. Si elle n’a rien à faire là, exclus-la avec un motif : la trace de la décision reste.">
      <form className="ui-bk-inline" onSubmit={submit}>
        <TextField label="Motif" required value={form.data.reason} onChange={(event) => form.setData('reason', event.target.value)} />
        <Button type="submit" loading={form.processing}>
          Exclure
        </Button>
      </form>
    </Card>
  )
}
