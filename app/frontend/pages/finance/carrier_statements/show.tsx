// LE RELEVÉ D'UN PORTEUR : en brouillon on corrige ses lignes, émis il est figé
// et attend son virement. Rendu par `Finance::CarrierStatementsController#show`.
import { Head, router } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import {
  ActionButton,
  Button,
  Card,
  Code,
  Confirm,
  CopyButton,
  Facts,
  Money,
  MoneyField,
  Notice,
  PageHeader,
  SearchableSelect,
  Status,
  Table,
  TextField,
  type Column,
  type Fact,
  type SelectOption,
  type StatusKind,
} from '../../../components/ui'
import { centsToInput, formatCents, isUnreadable, toCents } from '../../../utils/money'
import { keepScroll } from '../../../utils/visits'

type Line = { id: number; date: string | null; label: string; feeCents: number; sourceUrl: string | null; url: string }

export type Props = {
  guide: GuideProps
  statement: {
    person: string
    title: string
    period: string
    reference: string
    status: { kind: StatusKind; label: string }
    stage: 'draft' | 'issued' | 'invoiced' | 'paid'
    totalCents: number
    netCents: number
    // Ajoutée sur les repas par la société qui paie la personne.
    vat: { label: string; cents: number } | null
    remainingCents: number
    sentOn: string | null
    recipientEmail: string | null
    payee: string | null
    settled: boolean
    // Ce que la société qui paie la personne lui doit, sur les activités.
    personShareCents: number | null
  }
  lines: Line[]
  payments: { id: number; date: string; counterparty: string; cents: number; url: string }[]
  candidates: SelectOption[]
  repost: { from: string; to: string; url: string } | null
  reopen: { refusal: string | null; url: string } | null
  invoicing: { linked: { label: string; totalCents: number; status: string; date: string; url: string } | null; choices: SelectOption[]; url: string } | null
  urls: { index: string; self: string; issue: string; pay: string; payables: string; publicPage: string | null }
}

export default function Show({ guide, statement, lines, payments, candidates, repost, reopen, invoicing, urls }: Props) {
  const draft = statement.stage === 'draft'
  return (
    <>
      <Head title={`Relevé de ${statement.person}`} />
      <PageHeader
        dense
        crumbs={[{ label: 'Porteurs', href: urls.index }, { label: statement.person }]}
        title={`${statement.title}, ${statement.person}`}
        tags={<Status {...statement.status} />}
        phrase={statement.period}
        actions={
          draft ? (
            <>
              <ActionButton
                href={urls.self}
                method="delete"
                variant="ghost"
                icon="trash"
                confirm={{
                  title: 'Supprimer ce brouillon ?',
                  text: 'Ses prestations redeviendront disponibles pour un prochain relevé.',
                  confirmLabel: 'Supprimer le brouillon',
                  danger: true,
                }}
              >
                Supprimer le brouillon
              </ActionButton>
              <ActionButton
                href={urls.issue}
                variant="primary"
                confirm={{
                  title: 'Émettre ce relevé ?',
                  text: 'Le total se fige, l’écriture est passée et le mail part. Une correction demandera une contre-passation.',
                  confirmLabel: 'Émettre le relevé',
                }}
              >
                Émettre le relevé
              </ActionButton>
            </>
          ) : (
            urls.publicPage && (
              <Button href={urls.publicPage} external icon="external">
                La page du porteur
              </Button>
            )
          )
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {repost && (
          <Notice
            tone="todo"
            title={`Encore adressé à ${repost.from}`}
            action={
              <ActionButton
                small
                href={repost.url}
                confirm={{ title: `Repasser ce relevé au nom de ${repost.to} ?`, text: 'L’écriture actuelle sera contre-passée.', confirmLabel: 'Repasser le relevé' }}
              >
                Repasser au nom de {repost.to}
              </ActionButton>
            }
          >
            La fiche de {statement.person} dit de payer {repost.to}. Repasser le relevé contre-passe l’écriture et la repasse, même charge, avec la dette au nom de {repost.to}.
            Les deux écritures restent au grand livre, aucun email ne part.
          </Notice>
        )}
        {invoicing?.linked && (
          <Notice tone="ok" title="Déjà facturé">
            Compris dans la facture <a href={invoicing.linked.url}>{invoicing.linked.label}</a> du {invoicing.linked.date} ({formatCents(invoicing.linked.totalCents)},{' '}
            {invoicing.linked.status.toLowerCase()}). C’est elle qui porte la charge et la dette : rien à payer en plus.
          </Notice>
        )}
        <div className="ui-bk-split">
          <div className="ui-stack">
            <Card title="Les prestations" sub={draft && 'Corriger un montant ici le corrige aussi sur la prestation.'}>
              <Table
                caption="Les prestations du relevé"
                rows={lines}
                rowKey={(line) => line.id}
                columns={draft ? DRAFT_COLUMNS : COLUMNS}
                totals={{ label: statement.vat ? 'Total hors TVA' : 'Total', values: { fee: <Money cents={statement.netCents} strong /> } }}
              />
            </Card>
            {candidates.length > 0 && <AlreadyPaid candidates={candidates} remainingCents={statement.remainingCents} url={urls.pay} />}
            {invoicing && !invoicing.linked && <AlreadyInvoiced invoicing={invoicing} issued={!draft} />}
            {reopen && <Reopen reopen={reopen} email={statement.recipientEmail} invoiced={statement.stage === 'invoiced'} />}
          </div>
          <div className="ui-stack">
            <Card title="Le relevé">
              <Facts items={facts(statement)} />
              {statement.stage === 'issued' && !statement.settled && (
                <p className="ui-hint">
                  Il attend dans <a href={urls.payables}>« À payer »</a> et se solde par rapprochement, pas à la main.
                </p>
              )}
            </Card>
            {payments.length > 0 && (
              <Card title="Les paiements">
                <ul className="ui-bk-allocs">
                  {payments.map((payment) => (
                    <li key={payment.id}>
                      <span>
                        <a href={payment.url}>{payment.date}</a> <span className="ui-xp-sub">{payment.counterparty}</span>
                      </span>
                      <Money cents={payment.cents} />
                    </li>
                  ))}
                </ul>
                {statement.stage === 'issued' && <p className="ui-bk-rest">Reste à payer : {formatCents(statement.remainingCents)}</p>}
              </Card>
            )}
          </div>
        </div>
      </div>
    </>
  )
}

function facts(statement: Props['statement']): Fact[] {
  const { reference, sentOn, recipientEmail, payee, person, stage, personShareCents } = statement
  return [
    {
      label: 'Communication',
      value: (
        <>
          <Code>{reference}</Code> <CopyButton text={reference} />
        </>
      ),
    },
    ...(statement.vat
      ? [
          { label: 'Hors TVA', value: <Money cents={statement.netCents} /> },
          { label: statement.vat.label, value: <Money cents={statement.vat.cents} /> },
          { label: 'À payer', value: <Money cents={statement.totalCents} strong /> },
        ]
      : []),
    ...(payee ? [{ label: 'Adressé à', value: `${payee}, qui paie ${person}` }] : []),
    ...(personShareCents === null ? [] : [{ label: `Dû à ${person} par la société, pour ses activités`, value: <Money cents={personShareCents} strong /> }]),
    { label: 'Email', value: recipientEmail ?? 'Aucune adresse : partage le lien de la page à la main' },
    ...(stage === 'draft' ? [] : [{ label: 'Envoyé le', value: sentOn ?? 'Pas envoyé' }]),
  ]
}

// Brouillon : le montant se corrige dans la ligne, la réservation suit.
function Fee({ line }: { line: Line }) {
  const saved = centsToInput(line.feeCents)
  const [fee, setFee] = useState(saved)
  const [sending, setSending] = useState(false)
  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (isUnreadable(fee) || fee.trim() === '') return
    router.patch(line.url, { fee: centsToInput(toCents(fee)) }, { preserveScroll: true, preserveState: true, onStart: () => setSending(true), onFinish: () => setSending(false) })
  }
  return (
    <form className="ui-bk-fee" onSubmit={submit}>
      <MoneyField label={`Rémunération de ${line.label}`} hideLabel value={fee} onChange={(event) => setFee(event.target.value)} />
      <Button type="submit" small loading={sending} disabled={fee === saved}>
        Corriger
      </Button>
    </form>
  )
}

const COLUMNS: Column<Line>[] = [
  {
    key: 'label',
    label: 'Prestation',
    render: (line) =>
      line.sourceUrl ? (
        <a className="ui-row-t" href={line.sourceUrl}>
          {line.label}
        </a>
      ) : (
        line.label
      ),
  },
  { key: 'date', label: 'Date', render: (line) => line.date ?? '—' },
  { key: 'fee', label: 'Rémunération', align: 'right', mobile: 'aside', render: (line) => <Money cents={line.feeCents} /> },
]

const DRAFT_COLUMNS: Column<Line>[] = [
  ...COLUMNS.slice(0, 2),
  { key: 'fee', label: 'Rémunération', align: 'right', render: (line) => <Fee key={line.feeCents} line={line} /> },
  {
    key: 'actions',
    label: 'Gestes',
    align: 'right',
    actions: true,
    render: (line) => (
      <span className="ui-bk-gestures is-line">
        <ActionButton
          small
          variant="ghost"
          method="delete"
          href={line.url}
          data={{ pay: '1' }}
          confirm={{ title: 'Reporter cette prestation ?', text: 'Elle quitte ce relevé et reviendra au prochain.', confirmLabel: 'Reporter' }}
        >
          Reporter
        </ActionButton>
        <ActionButton
          small
          variant="ghost"
          method="delete"
          href={line.url}
          data={{ pay: '0' }}
          confirm={{
            title: 'Ne pas payer cette prestation ?',
            text: 'Sa rémunération passe à 0 € : elle ne reviendra sur aucun relevé.',
            confirmLabel: 'Ne pas payer',
            danger: true,
          }}
        >
          Ne pas payer
        </ActionButton>
      </span>
    ),
  },
]

// Payé sur facture, souvent en plusieurs fois et sans la référence du relevé :
// on retrouve la ligne ici au lieu de payer une seconde fois.
function AlreadyPaid({ candidates, remainingCents, url }: { candidates: SelectOption[]; remainingCents: number; url: string }) {
  const [entry, setEntry] = useState('')
  const [amount, setAmount] = useState('')
  const [sending, setSending] = useState(false)
  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (isUnreadable(amount)) return
    router.post(url, { cash_entry_id: entry, amount: centsToInput(toCents(amount)) }, { ...keepScroll, onStart: () => setSending(true), onFinish: () => setSending(false) })
  }
  return (
    <Card title="Déjà payé ?" sub="Payé sur facture ? Choisis la ligne de banque qui l’a réglé. Recommence pour chaque virement s’il y en a plusieurs.">
      <form className="ui-bk-pick" onSubmit={submit}>
        <SearchableSelect label="Ligne de banque sortante" options={candidates} value={entry} placeholder="Chercher par nom, communication ou montant" onChange={setEntry} />
        <MoneyField label="Montant" value={amount} placeholder={centsToInput(remainingCents)} onChange={(event) => setAmount(event.target.value)} />
        <Button type="submit" loading={sending} disabled={entry === ''}>
          Rapprocher
        </Button>
      </form>
    </Card>
  )
}

// Le tiers payé a déjà facturé ces prestations, parfois avec d'autres : la
// facture porte la charge et la dette, le relevé garde la trace.
function AlreadyInvoiced({ invoicing, issued }: { invoicing: NonNullable<Props['invoicing']>; issued: boolean }) {
  const [invoice, setInvoice] = useState('')
  const [asking, setAsking] = useState(false)
  const [sending, setSending] = useState(false)
  const send = () =>
    router.post(invoicing.url, { purchase_invoice_id: invoice }, { ...keepScroll, onStart: () => setSending(true), onFinish: () => { setSending(false); setAsking(false) } })
  return (
    <Card title="Déjà facturé ?" sub="Ces prestations sont dans une facture déjà reçue, seules ou avec d’autres ? Choisis-la : rien ne sera compté ni payé deux fois.">
      <form
        className="ui-bk-pick is-duo"
        onSubmit={(event) => {
          event.preventDefault()
          setAsking(true)
        }}
      >
        <SearchableSelect label="Facture reçue" options={invoicing.choices} value={invoice} placeholder="Chercher par numéro, date ou montant" onChange={setInvoice} />
        <Button type="submit" disabled={invoice === ''}>
          Lier à cette facture
        </Button>
      </form>
      <Confirm open={asking} title="Lier ce relevé à la facture ?" confirmLabel="Lier à cette facture" busy={sending} onConfirm={send} onCancel={() => setAsking(false)}>
        {issued ? 'Il quitte « À payer » et son écriture est contre-passée : la facture porte déjà la charge et la dette.' : 'Il ne sera pas comptabilisé : la facture porte déjà la charge et la dette.'}{' '}
        Aucun email ne part.
      </Confirm>
    </Card>
  )
}

// Émis, pas encore payé : il se rouvre pour être corrigé, puis réémis.
function Reopen({ reopen, email, invoiced }: { reopen: NonNullable<Props['reopen']>; email: string | null; invoiced: boolean }) {
  const [reason, setReason] = useState('')
  const [asking, setAsking] = useState(false)
  const [sending, setSending] = useState(false)
  if (reopen.refusal) {
    return (
      <Card title="Une erreur sur ce relevé ?">
        <p className="ui-body">Il ne se rouvre pas : {reopen.refusal}</p>
      </Card>
    )
  }
  const send = () => router.post(reopen.url, { reason }, { onStart: () => setSending(true), onFinish: () => setSending(false) })
  return (
    <Card
      title="Une erreur sur ce relevé ?"
      sub={`Rouvert, ${invoiced ? 'il est détaché de sa facture' : 'il quitte « À payer » et son écriture est contre-passée'}. Tu corriges ses lignes, puis tu le réémets : ${email ? `le relevé corrigé part à ${email}` : 'sans email, il se partage par son lien'}.`}
    >
      <form
        className="ui-bk-inline"
        onSubmit={(event) => {
          event.preventDefault()
          setAsking(true)
        }}
      >
        <TextField
          label="Pourquoi (facultatif, inscrit dans la contre-passation)"
          value={reason}
          placeholder="Rémunérations fausses, lignes en double…"
          onChange={(event) => setReason(event.target.value)}
        />
        <Button type="submit">Rouvrir en brouillon</Button>
      </form>
      <Confirm open={asking} title="Rouvrir ce relevé en brouillon ?" confirmLabel="Rouvrir en brouillon" busy={sending} onConfirm={send} onCancel={() => setAsking(false)}>
        {invoiced ? 'Il sera détaché de sa facture, qui ne change pas.' : 'Son écriture sera contre-passée. Les deux restent au grand livre.'}
      </Confirm>
    </Card>
  )
}
