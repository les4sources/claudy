// LA FICHE D'UNE NOTE DE FRAIS, vue de la compta : attribuer un compte et un
// pôle à chaque ligne, la traiter, la payer en espèces ou la rejeter, et poser
// une question à qui l'a remise. Rendu par `Finance::ExpenseReportsController#show`.
import { Head, Link, useForm } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { CommentThread, type ThreadProps } from '../../../components/comments/CommentThread'
import { PaperTickets, type PaperTicket } from '../../../components/expense_reports/PaperTickets'
import { Receipt, type ReceiptProps } from '../../../components/expense_reports/Receipt'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import {
  ActionButton,
  Button,
  Card,
  Code,
  DateField,
  Dialog,
  Facts,
  Icon,
  Money,
  Notice,
  PageHeader,
  SearchableSelect,
  Status,
  Table,
  TextArea,
  TextField,
  type Column,
  type SelectOption,
  type StatusKind,
} from '../../../components/ui'
import { formatCents } from '../../../utils/money'
import { plural } from '../../../utils/plural'
import { sendVisit } from '../../../utils/visits'

type Line = {
  id: number
  date: string
  label: string
  supplier: string | null
  team: string | null
  account: string | null
  accountId: string
  teamId: string
  amountCents: number
  receipt: ReceiptProps
  invoice: { label: string; url: string } | null
}

export type Props = {
  guide: GuideProps
  report: {
    id: number
    title: string
    status: { kind: StatusKind; label: string }
    stage: 'recorded' | 'processing' | 'paid' | 'rejected'
    totalCents: number
    settledCents: number
    mileage: boolean
    beneficiary: string | null
    iban: string | null
    entity: string | null
    submittedOn: string | null
    processedOn: string | null
    paidOn: string | null
    notes: string | null
    rejectionReason: string | null
    editable: boolean
    deletable: boolean
    lines: Line[]
    paperTickets: PaperTicket[]
  }
  attribution: { accounts: SelectOption[]; teams: SelectOption[] } | null
  today: string
  journalEntry: { reference: string; journal: string; date: string; lines: number; url: string } | null
  versions: { id: number; label: string; at: string; author: string | null }[]
  infoRequest: string | null
  thread: ThreadProps
  urls: { index: string; show: string; edit: string; process: string; reject: string; payInCash: string; unprocess: string }
}

export default function Show({ guide, report, attribution, today, journalEntry, versions, infoRequest, thread, urls }: Props) {
  return (
    <>
      <Head title={report.title} />
      <PageHeader
        dense
        crumbs={[{ label: 'Notes de frais', href: urls.index }, { label: report.title }]}
        title={report.title}
        tags={<Status {...report.status} />}
        phrase={[report.beneficiary, formatCents(report.totalCents)].filter(Boolean).join(' · ')}
        actions={
          <>
            {report.deletable && (
              <ActionButton
                href={urls.show}
                method="delete"
                variant="ghost"
                icon="trash"
                confirm={{ title: 'Supprimer cette note ?', text: 'Elle quitte la liste, chez toi comme chez la personne qui l’a remise.', confirmLabel: 'Supprimer la note', danger: true }}
              >
                Supprimer
              </ActionButton>
            )}
            {report.editable && (
              <Link className="ui-btn" href={urls.edit}>
                <Icon name="pencil" size={18} />
                Modifier
              </Link>
            )}
          </>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <PaperTickets tickets={report.paperTickets} />
        {report.rejectionReason && (
          <Notice tone="no" title="Note rejetée">
            {report.rejectionReason}
          </Notice>
        )}
        {attribution ? (
          <Attribution key={report.lines.map((line) => line.id).join('-')} report={report} attribution={attribution} today={today} urls={urls} />
        ) : (
          <Card title={report.mileage ? 'Les trajets' : 'Les dépenses'}>
            <Lines report={report} columns={IMPUTATION} />
          </Card>
        )}
        {report.stage === 'processing' && <CashPayment report={report} today={today} urls={urls} />}
        <div className="ui-bk-halves">
          <Card title="La note">
            <Facts
              missing="Pas encore"
              items={[
                { label: 'Bénéficiaire', value: report.beneficiary },
                { label: 'IBAN', value: report.iban ? <Code>{report.iban}</Code> : <Status kind="todo" label="Pas d’IBAN sur sa fiche : impossible de virer" /> },
                { label: 'Structure', value: report.entity },
                { label: 'Remise le', value: report.submittedOn },
                { label: 'Traitée le', value: report.processedOn },
                { label: 'Payée le', value: report.paidOn },
                ...(report.settledCents > 0 ? [{ label: 'Réglé', value: `${formatCents(report.settledCents)} sur ${formatCents(report.totalCents)}` }] : []),
                ...(report.notes ? [{ label: 'Notes', value: <span className="ui-bk-pre">{report.notes}</span> }] : []),
              ]}
            />
          </Card>
          <Card title="Pièce comptable">
            {journalEntry ? (
              <p className="ui-body">
                <a href={journalEntry.url}>{journalEntry.reference}</a>, du {journalEntry.date} ({plural(journalEntry.lines, 'ligne')}).
              </p>
            ) : (
              <p className="ui-body">Aucune écriture : la note n’est pas passée en traitement.</p>
            )}
            <ul className="ui-bk-allocs" aria-label="Historique">
              {versions.map((version) => (
                <li key={version.id}>
                  <span>
                    {version.label} le {version.at}
                  </span>
                  <span className="ui-xp-sub">{version.author}</span>
                </li>
              ))}
            </ul>
          </Card>
        </div>
        {infoRequest && <InfoRequest name={infoRequest} thread={thread} />}
        <CommentThread thread={thread} />
      </div>
    </>
  )
}

const IMPUTATION: Column<Line>[] = [
  { key: 'account', label: 'Compte', render: (line) => line.account ?? <Status kind="todo" label="Compte à attribuer" /> },
  { key: 'team', label: 'Pôle', render: (line) => line.team ?? '—' },
]

function Lines({ report, columns }: { report: Props['report']; columns: Column<Line>[] }) {
  return (
    <Table
      caption={report.mileage ? 'Les trajets de la note' : 'Les dépenses de la note'}
      rows={report.lines}
      rowKey={(line) => line.id}
      columns={[
        {
          key: 'label',
          label: report.mileage ? 'Trajet' : 'Dépense',
          render: (line) => (
            <>
              <b>{line.label}</b>
              <div className="ui-xp-sub">{[line.date, line.supplier].filter(Boolean).join(' · ')}</div>
              {line.invoice && (
                <div>
                  <Link className="ui-card-link" href={line.invoice.url}>
                    {line.invoice.label}
                  </Link>
                </div>
              )}
            </>
          ),
        },
        ...columns,
        ...(report.mileage ? [] : [{ key: 'receipt', label: 'Pièce', render: (line: Line) => <Receipt receipt={line.receipt} /> }]),
        { key: 'amount', label: 'Montant', align: 'right', mobile: 'aside', render: (line) => <Money cents={line.amountCents} /> },
      ]}
      totals={{ label: 'Total', values: { amount: <Money cents={report.totalCents} strong /> } }}
    />
  )
}

// Le compte et le pôle s'attribuent ICI, au traitement (Michael, 2026-10-18) :
// choisir et traiter, c'est le même envoi.
function Attribution({ report, attribution, today, urls }: { report: Props['report']; attribution: NonNullable<Props['attribution']>; today: string; urls: Props['urls'] }) {
  const form = useForm({
    accounts: Object.fromEntries(report.lines.map((line) => [line.id, line.accountId])),
    teams: Object.fromEntries(report.lines.map((line) => [line.id, line.teamId])),
    processedOn: today,
  })
  const { accounts, teams, processedOn } = form.data
  const missing = report.lines.filter((line) => !accounts[line.id]).length
  const [rejecting, setRejecting] = useState(false)

  const submit = (event: FormEvent) => {
    event.preventDefault()
    // Les noms que lit `start_processing`.
    form.transform((data) => ({ accounts: data.accounts, teams: data.teams, processed_on: data.processedOn }) as never)
    form.post(urls.process, { preserveScroll: true, preserveState: true })
  }

  const columns: Column<Line>[] = [
    {
      key: 'account',
      label: 'Compte de charge',
      render: (line) => (
        <SearchableSelect
          label={`Compte de charge pour « ${line.label} »`}
          hideLabel
          clearable
          options={attribution.accounts}
          value={accounts[line.id]}
          placeholder="Compte à attribuer"
          onChange={(value) => form.setData('accounts', { ...accounts, [line.id]: value })}
        />
      ),
    },
    {
      key: 'team',
      label: 'Pôle',
      render: (line) => (
        <SearchableSelect
          label={`Pôle pour « ${line.label} »`}
          hideLabel
          clearable
          options={attribution.teams}
          value={teams[line.id]}
          placeholder="Aucun pôle"
          onChange={(value) => form.setData('teams', { ...teams, [line.id]: value })}
        />
      ),
    },
  ]

  return (
    <>
      <form onSubmit={submit}>
        <Card
          title="Traiter la note"
          sub={missing > 0 ? `${missing === 1 ? 'Un compte est' : `${missing} comptes sont`} encore à attribuer.` : 'Vérifie le compte et le pôle de chaque ligne.'}
        >
          <Lines report={report} columns={columns} />
          <div className="ui-bk-inline ui-bk-process">
            <DateField label="Date de la pièce" value={processedOn} onChange={(event) => form.setData('processedOn', event.target.value)} />
            <span className="ui-bk-gestures">
              <Button variant="ghost" onClick={() => setRejecting(true)}>
                Rejeter la note
              </Button>
              <Button type="submit" variant="primary" loading={form.processing}>
                Passer en traitement
              </Button>
            </span>
          </div>
          <p className="ui-hint">La note reçoit son numéro de pièce, son écriture d’achat part au grand livre, et elle rejoint la file À payer. Après ça, elle ne se modifie plus.</p>
        </Card>
      </form>
      <RejectDialog open={rejecting} onClose={() => setRejecting(false)} url={urls.reject} />
    </>
  )
}

function RejectDialog({ open, onClose, url }: { open: boolean; onClose: () => void; url: string }) {
  const [reason, setReason] = useState('')
  const [sending, setSending] = useState(false)
  const reject = () => {
    setSending(true)
    sendVisit('post', url, { rejection_reason: reason }, { preserveState: false })
      .catch(() => {})
      .finally(() => setSending(false))
  }
  return (
    <Dialog
      open={open}
      onClose={onClose}
      title="Rejeter cette note ?"
      footer={
        <>
          <Button onClick={onClose}>Annuler</Button>
          <Button variant="danger" loading={sending} disabled={reason.trim() === ''} onClick={reject}>
            Rejeter la note
          </Button>
        </>
      }
    >
      <TextArea
        label="Motif du rejet"
        rows={3}
        required
        value={reason}
        placeholder="Ticket illisible, dépense hors budget…"
        hint="La personne le lira sur sa note."
        onChange={(event) => setReason(event.target.value)}
      />
    </Dialog>
  )
}

function CashPayment({ report, today, urls }: { report: Props['report']; today: string; urls: Props['urls'] }) {
  const [paidOn, setPaidOn] = useState(today)
  return (
    <Card title="Rembourser" sub="Par virement : la note est dans la file À payer, et le virement se rapproche ensuite dans « À affecter ». En espèces, note-le ici.">
      <div className="ui-bk-inline">
        <DateField label="Payée le" value={paidOn} onChange={(event) => setPaidOn(event.target.value)} />
        <span className="ui-bk-gestures">
          <ActionButton
            variant="ghost"
            href={urls.unprocess}
            confirm={{
              title: 'Contre-passer l’écriture ?',
              text: 'La note redevient modifiable et garde son numéro de pièce.',
              confirmLabel: 'Contre-passer',
            }}
          >
            Contre-passer l’écriture
          </ActionButton>
          <ActionButton
            variant="primary"
            href={urls.payInCash}
            data={{ paid_on: paidOn }}
            confirm={{
              title: `Sortir ${formatCents(report.totalCents)} de la caisse ?`,
              text: 'La sortie de caisse est enregistrée et la note passe « Payée ».',
              confirmLabel: 'Marquer payée en espèces',
            }}
          >
            Marquer payée en espèces
          </ActionButton>
        </span>
      </div>
    </Card>
  )
}

// Un commentaire ordinaire, avec un drapeau qui interpelle NOMMÉMENT la
// personne : sans lui, la question se noie dans le fil.
function InfoRequest({ name, thread }: { name: string; thread: ThreadProps }) {
  const [body, setBody] = useState('')
  const [sending, setSending] = useState(false)
  const submit = (event: FormEvent) => {
    event.preventDefault()
    setSending(true)
    sendVisit('post', thread.createUrl, {
      info_request: '1',
      comment: { commentable_type: thread.commentableType, commentable_id: thread.commentableId, body },
    })
      .then(() => setBody(''))
      .catch(() => {})
      .finally(() => setSending(false))
  }
  return (
    <Card title="Il manque quelque chose ?" sub={`${name} reçoit ta question nommément, et te répond dans les commentaires.`}>
      <form className="ui-bk-inline" onSubmit={submit}>
        <TextField label="Ta question" required value={body} placeholder="Il manque le ticket du 12/08, tu l’as ?" onChange={(event) => setBody(event.target.value)} />
        <Button type="submit" loading={sending}>
          Demander une info
        </Button>
      </form>
    </Card>
  )
}
