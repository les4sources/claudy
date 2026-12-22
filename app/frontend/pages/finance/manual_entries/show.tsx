// Comptabilité › Opérations diverses › une opération (Michael, 2026-12-22) :
// ses lignes, son motif, sa pièce, et les deux seuls gestes qu'elle accepte :
// l'extourne au 1er jour de l'exercice suivant, ou la contre-passation.
// Rendu par `Finance::ManualEntriesController#show`.
import { Head, Link, useForm } from '@inertiajs/react'
import { useState } from 'react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import {
  ActionButton,
  Button,
  Card,
  Code,
  DateField,
  Dialog,
  Facts,
  FormErrors,
  Money,
  Notice,
  PageHeader,
  Status,
  Table,
  TextArea,
  type Column,
} from '../../../components/ui'

export type EntryLine = {
  id: number
  accountCode: string
  accountName: string
  thirdParty: string | null
  team: string | null
  label: string | null
  debitCents: number
  creditCents: number
  ledgerUrl: string
}

export type Props = {
  guide: GuideProps
  entry: {
    id: number
    reference: string | null
    label: string
    reason: string
    entity: string
    dateLabel: string
    entryDate: string
    author: string | null
    postedLabel: string | null
    locked: boolean
    fiscalYear: string | null
    piece: { name: string; url: string } | null
    totalCents: number
    lines: EntryLine[]
    extourneOf: { reference: string; url: string | null } | null
    extourne: { reference: string | null; url: string } | null
    reversal: { reference: string; dateLabel: string; by: string | null } | null
  }
  canExtourne: boolean
  extourneDateLabel: string
  extourneYearMissing: boolean
  canReverse: boolean
  reverseDefaultDate: string
  urls: { index: string; extourne: string; reverse: string; fiscalYears: string }
}

export default function Show({ guide, entry, canExtourne, extourneDateLabel, extourneYearMissing, canReverse, reverseDefaultDate, urls }: Props) {
  const [reversing, setReversing] = useState(false)

  const columns: Column<EntryLine>[] = [
    {
      key: 'account',
      label: 'Compte',
      mobile: 'title',
      render: (line) => (
        <>
          <a href={line.ledgerUrl}>
            <Code>{line.accountCode}</Code> {line.accountName}
          </a>
          {line.label && <div className="ui-small ui-muted">{line.label}</div>}
        </>
      ),
    },
    { key: 'thirdParty', label: 'Tiers', render: (line) => line.thirdParty ?? '—' },
    { key: 'team', label: 'Pôle', render: (line) => line.team ?? '—' },
    { key: 'debit', label: 'Débit', align: 'right', render: (line) => (line.debitCents > 0 ? <Money cents={line.debitCents} /> : '') },
    { key: 'credit', label: 'Crédit', align: 'right', render: (line) => (line.creditCents > 0 ? <Money cents={line.creditCents} /> : '') },
  ]

  const state = entry.reversal ? (
    <Status kind="off" label="Contre-passée" />
  ) : entry.extourne ? (
    <Status kind="ok" label="Extournée" />
  ) : entry.extourneOf ? (
    <Status kind="pre" label="Extourne" />
  ) : null

  return (
    <>
      <Head title={entry.reference ?? entry.label} />
      <PageHeader
        over={`Comptabilité · Opérations diverses · ${entry.entity}`}
        title={entry.label}
        crumbs={[{ label: 'Opérations diverses', href: urls.index }, { label: entry.reference ?? 'Opération' }]}
        tags={state}
        phrase={`${entry.reference ?? ''} du ${entry.dateLabel}`}
        actions={
          <>
            {canExtourne && !extourneYearMissing && (
              <ActionButton
                href={urls.extourne}
                variant="primary"
                icon="undo"
                confirm={{
                  title: `Extourner au ${extourneDateLabel} ?`,
                  text: 'La même opération, débits et crédits inversés, passe au premier jour de l’exercice suivant. Elle garde le lien vers celle-ci.',
                  confirmLabel: 'Passer l’extourne',
                  cancelLabel: 'Ne rien passer',
                }}
              >
                Extourner
              </ActionButton>
            )}
            {canReverse && (
              <Button onClick={() => setReversing(true)} variant="ghost">
                Contre-passer
              </Button>
            )}
          </>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {canExtourne && extourneYearMissing && (
          <Notice
            tone="todo"
            title="L’exercice suivant n’est pas ouvert"
            action={
              <Button small href={urls.fiscalYears}>
                Ouvrir les exercices
              </Button>
            }
          >
            L’extourne se passe au {extourneDateLabel} : crée d’abord cet exercice, ou rouvre-le s’il est clôturé.
          </Notice>
        )}
        {entry.reversal && (
          <Notice tone="info" title={`Contre-passée par ${entry.reversal.reference}`}>
            Le {entry.reversal.dateLabel}
            {entry.reversal.by ? ` · ${entry.reversal.by}` : ''}. Les deux écritures restent au grand livre.
          </Notice>
        )}
        <Card title="L’opération">
          <Facts
            items={[
              { label: 'Structure', value: entry.entity },
              { label: 'Date', value: entry.dateLabel },
              { label: 'Référence', value: entry.reference ? <Code>{entry.reference}</Code> : null },
              { label: 'Exercice', value: entry.fiscalYear ? `${entry.fiscalYear}${entry.locked ? ' (clôturé)' : ''}` : null },
              { label: 'Motif', value: entry.reason },
              { label: 'Passée par', value: entry.author ? `${entry.author}${entry.postedLabel ? `, le ${entry.postedLabel}` : ''}` : entry.postedLabel },
              { label: 'Pièce', value: entry.piece ? <a href={entry.piece.url}>{entry.piece.name}</a> : null },
              {
                label: 'Extourne de',
                value: entry.extourneOf ? entry.extourneOf.url ? <Link href={entry.extourneOf.url}>{entry.extourneOf.reference}</Link> : entry.extourneOf.reference : null,
              },
              { label: 'Extournée par', value: entry.extourne ? <Link href={entry.extourne.url}>{entry.extourne.reference}</Link> : null },
            ].filter((fact) => !['Extourne de', 'Extournée par'].includes(fact.label) || fact.value)}
            missing="—"
          />
        </Card>
        <Card title="Les lignes">
          <Table
            columns={columns}
            rows={entry.lines}
            rowKey={(line) => line.id}
            caption="Lignes de l’opération"
            totals={{
              label: 'Total',
              values: { debit: <Money cents={entry.totalCents} strong />, credit: <Money cents={entry.totalCents} strong /> },
            }}
          />
        </Card>
      </div>
      <ReverseDialog open={reversing} onClose={() => setReversing(false)} url={urls.reverse} defaultDate={reverseDefaultDate} />
    </>
  )
}

function ReverseDialog({ open, onClose, url, defaultDate }: { open: boolean; onClose: () => void; url: string; defaultDate: string }) {
  const form = useForm({ entryDate: defaultDate, reason: '' })
  const errors = form.errors as Record<string, string | undefined>
  const error = (key: string) => errors[`reversal.${key}`]

  const submit = () => {
    form.transform((data) => ({ reversal: { entry_date: data.entryDate, reason: data.reason } }))
    form.post(url, { preserveScroll: true, onSuccess: () => onClose() })
  }

  return (
    <Dialog
      open={open}
      onClose={onClose}
      title="Contre-passer cette opération ?"
      dirty={form.isDirty}
      footer={
        <>
          <Button small variant="danger" loading={form.processing} onClick={submit}>
            Contre-passer
          </Button>
          <Button small onClick={onClose}>
            Garder l’opération
          </Button>
        </>
      }
    >
      <div className="ui-form">
        <FormErrors errors={errors} labels={{ entryDate: 'Date', reason: 'Motif', base: 'Opération' }} />
        <p className="ui-body">L’écriture inverse passe à la date choisie. L’opération et sa contre-passation restent toutes deux au grand livre.</p>
        <DateField label="Date de la contre-passation" value={form.data.entryDate} error={error('entryDate')} onChange={(event) => form.setData('entryDate', event.target.value)} />
        <TextArea label="Motif" rows={2} value={form.data.reason} error={error('reason')} hint="Ce qui était faux." onChange={(event) => form.setData('reason', event.target.value)} />
      </div>
    </Dialog>
  )
}
