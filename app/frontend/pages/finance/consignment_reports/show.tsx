// UN RELEVÉ DE DÉPÔT-VENTE : ce que l'artisan a déclaré, combien on lui doit,
// et le seul geste qui reste à faire. Rendu par
// `Finance::ConsignmentReportsController#show`.
import { Head, router, useForm } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { Amount, parts } from '../../../components/finance/Amount'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import {
  ActionButton,
  Button,
  Card,
  CheckboxField,
  Empty,
  Facts,
  FormErrors,
  Money,
  MoneyField,
  Notice,
  PageHeader,
  SearchableSelect,
  Status,
  Table,
  TextField,
  UnsavedGuard,
  type Column,
  type SelectOption,
  type StatusKind,
} from '../../../components/ui'
import { centsToInput, formatCents, isUnreadable, toCents } from '../../../utils/money'
import { keepScroll } from '../../../utils/visits'

type Line = { id: number; label: string; quantity: number; unitPriceCents: number; amountCents: number }

type Step =
  | { kind: 'verify' | 'settle' | 'await_transfer' | 'await_invoice' | 'done' }
  | { kind: 'repost'; code: string; entity: string | null }

export type Props = {
  guide: GuideProps
  report: {
    reference: string
    consignor: string
    period: string
    status: { kind: StatusKind; label: string }
    editable: boolean
    sheetNumbers: string | null
    frozenOn: string | null
    settledOn: string | null
    commissionPercent: number
    grossCents: number
    commissionCents: number
    netCents: number
    settlement: string
    iban: string | null
    entryUrl: string | null
  }
  lines: Line[]
  bank: {
    declaredCents: number
    receivedCents: number
    cashCents: number
    gapCents: number
    transfers: { id: number; date: string; communication: string | null; cents: number; url: string }[]
  }
  invoicing: {
    linked: { label: string; status: string; totalCents: number; url: string; gapCents: number; unlinkUrl: string } | null
    choices: SelectOption[]
    urls: { link: string; newInvoice: string }
  } | null
  step: Step
  urls: { index: string; self: string; verify: string; settle: string; repost: string; payables: string }
}

export default function Show({ guide, report, lines, bank, invoicing, step, urls }: Props) {
  const title = `${report.consignor}, ${report.period}`
  return (
    <>
      <Head title={title} />
      <PageHeader
        dense
        crumbs={[{ label: 'Dépôt-vente', href: urls.index }, { label: report.reference }]}
        title={title}
        tags={<Status {...report.status} />}
        phrase={`${formatCents(report.netCents)} pour l’artisan`}
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <div className="ui-bk-split">
          <div className="ui-stack">
            <Card title="Ce que l’artisan a déclaré" sub={linesNote(report)}>
              {lines.length === 0 ? (
                <Empty>Rien de déclaré pour l’instant.</Empty>
              ) : report.editable ? (
                <LinesForm key={JSON.stringify(lines)} lines={lines} url={urls.self} />
              ) : (
                <Table
                  caption="Les ventes déclarées"
                  rows={lines}
                  rowKey={(line) => line.id}
                  columns={COLUMNS}
                  totals={{ label: 'Ventes brutes', values: { amount: <Money cents={report.grossCents} strong /> } }}
                />
              )}
            </Card>
            {invoicing && <Invoicing invoicing={invoicing} consignor={report.consignor} />}
            <Bank bank={bank} />
          </div>
          <div className="ui-stack">
            <NextStep step={step} consignor={report.consignor} urls={urls} />
            <Card title="Le compte">
              <Facts
                items={[
                  { label: 'Ventes brutes', value: <Money cents={report.grossCents} /> },
                  { label: `Commission (${report.commissionPercent} %)`, value: <Money cents={report.commissionCents} /> },
                  { label: 'Net artisan', value: <Money cents={report.netCents} strong /> },
                  { label: 'Règlement', value: report.settlement },
                  ...(report.iban ? [{ label: 'IBAN', value: report.iban }] : []),
                  ...(report.settledOn ? [{ label: 'Réglé le', value: report.settledOn }] : []),
                  ...(report.entryUrl ? [{ label: 'Écriture', value: <a className="ui-card-link" href={report.entryUrl}>Voir l’écriture</a> }] : []),
                ]}
              />
            </Card>
          </div>
        </div>
      </div>
    </>
  )
}

function linesNote({ editable, frozenOn, sheetNumbers }: Props['report']) {
  return [editable ? 'Chaque correction est tracée.' : frozenOn && `Figé le ${frozenOn}.`, sheetNumbers && `Feuilles n° ${sheetNumbers}.`].filter(Boolean).join(' ')
}

const COLUMNS: Column<Line>[] = [
  { key: 'label', label: 'Article', render: (line) => <b>{line.label}</b> },
  { key: 'quantity', label: 'Quantité', align: 'right', render: (line) => line.quantity },
  { key: 'price', label: 'Prix unitaire', align: 'right', render: (line) => <Money cents={line.unitPriceCents} /> },
  { key: 'amount', label: 'Montant', align: 'right', mobile: 'aside', render: (line) => <Money cents={line.amountCents} /> },
]

// Corriger ce que l'artisan a déclaré, tant que rien n'est figé.
function LinesForm({ lines, url }: { lines: Line[]; url: string }) {
  const form = useForm({
    lines: lines.map((line) => ({ id: line.id, label: line.label, quantity: String(line.quantity), price: centsToInput(line.unitPriceCents), removed: false })),
  })
  const drafts = form.data.lines
  const change = (index: number, patch: Partial<(typeof drafts)[number]>) => {
    form.setData('lines', drafts.map((line, i) => (i === index ? { ...line, ...patch } : line)))
    form.clearErrors()
  }
  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (drafts.some((line) => !line.removed && (line.price.trim() === '' || isUnreadable(line.price)))) {
      form.setError('lines', 'Un prix manque, ou ne se lit pas.')
      return
    }
    form.transform((all) => ({
      consignment_report: {
        consignment_report_lines_attributes: Object.fromEntries(
          all.lines.map((line, index) => [
            index,
            line.removed ? { id: line.id, _destroy: '1' } : { id: line.id, label: line.label, quantity: line.quantity, unit_price: centsToInput(toCents(line.price)) },
          ]),
        ),
      },
    }))
    form.patch(url, keepScroll)
  }
  return (
    <form className="ui-bk-alloc" onSubmit={submit} noValidate>
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <FormErrors errors={form.errors as Record<string, string>} labels={ERRORS} />
      {drafts.map((line, index) => (
        <div key={line.id} className="ui-bk-sold">
          <TextField label="Article" hideLabel={index > 0} value={line.label} disabled={line.removed} onChange={(event) => change(index, { label: event.target.value })} />
          <TextField
            label="Quantité"
            hideLabel={index > 0}
            type="number"
            min={1}
            value={line.quantity}
            disabled={line.removed}
            onChange={(event) => change(index, { quantity: event.target.value })}
          />
          <MoneyField label="Prix unitaire" hideLabel={index > 0} value={line.price} disabled={line.removed} onChange={(event) => change(index, { price: event.target.value })} />
          <CheckboxField label="Retirer" aria-label={`Retirer ${line.label}`} checked={line.removed} onChange={(event) => change(index, { removed: event.target.checked })} />
        </div>
      ))}
      <div className="ui-form-act">
        <Button type="submit" loading={form.processing} disabled={!form.isDirty}>
          Enregistrer les corrections
        </Button>
      </div>
    </form>
  )
}

const ERRORS = {
  lines: 'Les ventes',
  'consignmentReportLines.label': 'Article',
  'consignmentReportLines.quantity': 'Quantité',
  'consignmentReportLines.unitPriceCents': 'Prix unitaire',
}

// CE QU'IL RESTE À FAIRE : vérifier, puis régler. Le paiement, lui, est un
// rapprochement.
function NextStep({ step, consignor, urls }: { step: Step; consignor: string; urls: Props['urls'] }) {
  return (
    <Card title="Ce qu’il reste à faire">
      {step.kind === 'verify' && (
        <>
          <p className="ui-body">Vérifier fige les totaux et le taux de commission : c’est sur eux qu’on paie.</p>
          <div className="ui-bk-gestures">
            <ActionButton
              variant="primary"
              href={urls.verify}
              confirm={{ title: 'Vérifier ce relevé ?', text: 'Ses lignes ne se corrigeront plus.', confirmLabel: 'Vérifier ce relevé' }}
            >
              Vérifier ce relevé
            </ActionButton>
          </div>
        </>
      )}
      {step.kind === 'settle' && (
        <>
          <p className="ui-body">Passer l’écriture met le relevé dans « À payer ». Le virement se rapproche ensuite depuis la banque.</p>
          <div className="ui-bk-gestures">
            <ActionButton variant="primary" href={urls.settle}>
              Régler par virement
            </ActionButton>
          </div>
        </>
      )}
      {step.kind === 'repost' && (
        <>
          <p className="ui-body">
            L’écriture passée ne suit plus le mode de règlement de {consignor}. La repasser la contre-passe et porte la charge en {step.code} sur {step.entity ?? 'l’entité attendue'}.
            Les deux écritures restent au grand livre.
          </p>
          <div className="ui-bk-gestures">
            <ActionButton variant="primary" href={urls.repost}>
              Repasser l’écriture
            </ActionButton>
          </div>
        </>
      )}
      {step.kind === 'await_transfer' && (
        <p className="ui-body">
          L’écriture est passée. Le relevé attend son virement dans <a href={urls.payables}>« À payer »</a>.
        </p>
      )}
      {step.kind === 'await_invoice' && <p className="ui-body">En attente de la facture de {consignor}.</p>}
      {step.kind === 'done' && <p className="ui-body">Ce relevé est réglé, il n’y a plus rien à faire.</p>}
    </Card>
  )
}

// L'artisan facture : on relie sa facture d'achat, dont le paiement solde le
// relevé.
function Invoicing({ invoicing: { linked, choices, urls }, consignor }: { invoicing: NonNullable<Props['invoicing']>; consignor: string }) {
  const [invoice, setInvoice] = useState('')
  return (
    <Card title="La facture attendue" sub={`${consignor} facture ses ventes : payer sa facture d’achat solde ce relevé.`}>
      {linked ? (
        <div className="ui-stack">
          <div className="ui-bk-inline">
            <p className="ui-body">
              <a href={linked.url}>{linked.label}</a> · {formatCents(linked.totalCents)} · {linked.status}
            </p>
            <ActionButton small variant="ghost" href={linked.unlinkUrl} confirm={{ title: 'Détacher cette facture ?', text: 'Le relevé attendra de nouveau sa facture.', confirmLabel: 'Détacher la facture' }}>
              Détacher la facture
            </ActionButton>
          </div>
          {linked.gapCents !== 0 && (
            <Notice tone="todo" title={`Écart de ${formatCents(Math.abs(linked.gapCents))}`}>
              La facture demande {linked.gapCents > 0 ? 'plus' : 'moins'} que le net du relevé : à voir avec {consignor}.
            </Notice>
          )}
        </div>
      ) : choices.length > 0 ? (
        <form
          className="ui-bk-inline"
          onSubmit={(event) => {
            event.preventDefault()
            router.post(urls.link, { purchase_invoice_id: invoice }, keepScroll)
          }}
        >
          <SearchableSelect label="Facture d’achat" options={choices} value={invoice} placeholder="Chercher une facture" onChange={setInvoice} />
          <Button type="submit" disabled={invoice === ''}>
            Lier la facture
          </Button>
        </form>
      ) : (
        <Empty>
          Aucune facture d’achat de cet artisan n’est encore enregistrée. <a href={urls.newInvoice}>Enregistrer une facture</a>
        </Empty>
      )}
    </Card>
  )
}

// La banque sert de contrôle. Un écart n'empêche rien : il se voit.
function Bank({ bank }: { bank: Props['bank'] }) {
  const received = parts('Reçu en banque', bank.transfers.map((transfer) => [[transfer.date, transfer.communication].filter(Boolean).join(' · '), transfer.cents, { href: transfer.url }]))
  const gap = parts('Écart', [['Déclaré', bank.declaredCents], ['Reçu en banque', bank.receivedCents, received, 'minus'], ['Espèces déclarées', bank.cashCents, null, 'minus']])
  return (
    <Card title="Déclaré face à la banque" sub="Les virements rattachés à l’artisan sur ce mois.">
      <div className="ui-stack">
        <Facts
          items={[
            { label: 'Déclaré', value: <Money cents={bank.declaredCents} /> },
            { label: 'Reçu en banque', value: <Amount cents={bank.receivedCents} detail={received} /> },
            { label: 'Espèces déclarées', value: <Money cents={bank.cashCents} /> },
            { label: 'Écart', value: <Amount cents={bank.gapCents} detail={gap} strong /> },
          ]}
        />
        {bank.gapCents !== 0 && (
          <Notice tone="todo">
            {bank.gapCents > 0
              ? 'Déclaré plus que ce qui est entré : un virement pas encore rattaché, un impayé, ou un mauvais QR.'
              : 'Entré plus que ce qui a été déclaré : une vente oubliée sur la feuille, ou un virement rattaché au mauvais mois.'}
          </Notice>
        )}
        {bank.transfers.length > 0 && (
          <ul className="ui-bk-allocs">
            {bank.transfers.map((transfer) => (
              <li key={transfer.id}>
                <span>
                  <a href={transfer.url}>{transfer.date}</a> <span className="ui-xp-sub">{transfer.communication}</span>
                </span>
                <Money cents={transfer.cents} />
              </li>
            ))}
          </ul>
        )}
      </div>
    </Card>
  )
}
