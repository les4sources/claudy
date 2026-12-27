import { useState, type FormEvent, type ReactNode } from 'react'

import { formatCents } from '../../utils/money'
import { sendVisit } from '../../utils/visits'
import { ActionButton, Button, Card, ChoiceField, DateField, Disclosure, SearchableSelect, TextField } from '../ui'
import { ReasonForm } from './ReasonForm'
import type { InvoiceSheet } from './sheet'

type Settled = NonNullable<InvoiceSheet['invoice']['settled']>['via']

// ET MAINTENANT ? Les gestes que le statut permet, un seul par intention.
export function NextSteps({ sheet }: { sheet: InvoiceSheet }) {
  return (
    <Card title="Et maintenant ?">
      <div className="ui-stack">{steps(sheet)}</div>
    </Card>
  )
}

function steps(sheet: InvoiceSheet): ReactNode {
  switch (sheet.invoice.stage) {
    case 'to_process':
    case 'disputed':
      return <ToProcess sheet={sheet} />
    case 'to_validate':
      return <ToValidate sheet={sheet} />
    case 'member_paid':
      return <MemberPaid sheet={sheet} />
    case 'to_pay':
      return <ToPay sheet={sheet} />
    default:
      return (
        <p className="ui-body">
          {sheet.invoice.creditNote ? sheet.invoice.status.label : 'Payée'} le {sheet.invoice.paidOn}.
        </p>
      )
  }
}

const AFTER_SUBMIT: Record<Settled, string> = {
  bank: 'Déjà réglée par la banque : l’écriture passe au journal des achats, mais la facture n’ira pas dans « À payer ».',
  cash: 'Payée en espèces : la sortie de caisse se crée en même temps que l’écriture.',
  direct_debit: 'Domiciliée : elle ira dans « À payer » sans pouvoir partir en virement, la banque la prélève.',
  offset: 'Réglée par compensation : l’écriture passe au journal des achats, mais la facture n’ira pas dans « À payer ».',
}

function ToProcess({ sheet: { invoice, editor, urls } }: { sheet: InvoiceSheet }) {
  const label = invoice.creditNote ? 'Comptabiliser la note de crédit' : invoice.settled ? 'Comptabiliser' : 'Envoyer au paiement'
  return (
    <>
      {editor ? (
        <ActionButton variant="primary" href={urls.submit}>
          {label}
        </ActionButton>
      ) : (
        <p className="ui-body">La comptabilité doit encore la traiter.</p>
      )}
      {editor && invoice.settled && <p className="ui-hint">{AFTER_SUBMIT[invoice.settled.via]}</p>}
      {invoice.validationTeam && <p className="ui-hint">Cette facture demande l’aval du pôle {invoice.validationTeam} : elle s’arrêtera à « À valider ».</p>}
      {invoice.stage === 'disputed'
        ? editor && <ActionButton href={urls.reopen}>Remettre en traitement</ActionButton>
        : <ReasonForm href={urls.dispute} label="Quelque chose ne va pas ?" button="Contester" />}
    </>
  )
}

// Le miroir du lien reçu par email : mêmes règles, même trace. Qui n'est pas du
// pôle voit l'attente, pas les boutons.
function ToValidate({ sheet: { invoice, urls } }: { sheet: InvoiceSheet }) {
  if (!invoice.canValidate) {
    return <p className="ui-body">En attente du pôle {invoice.validationTeam ?? 'concerné'}. Ses membres la retrouvent dans le récapitulatif email du lundi matin.</p>
  }
  return (
    <>
      <ActionButton variant="primary" href={urls.validateByTeam} data={{ decision: 'approve' }}>
        Je valide cette facture
      </ActionButton>
      <p className="ui-hint">Elle passe « À payer », et son écriture part au journal des achats.</p>
      <ReasonForm href={urls.validateByTeam} data={{ decision: 'reject' }} label="Elle ne va pas ?" button="Contester" />
    </>
  )
}

function MemberPaid({ sheet: { settlingReports, editor, urls } }: { sheet: InvoiceSheet }) {
  return (
    <>
      {settlingReports.map((report) => (
        <p key={report.id} className="ui-body">
          Payée par {report.human}, remboursée par {editor ? <a href={report.url}>{report.title}</a> : report.title} ({report.status}).
        </p>
      ))}
      <p className="ui-hint">
        {settlingReports.length > 0
          ? 'La charge passe au grand livre avec la note de frais : cette facture ne se comptabilise pas elle-même.'
          : 'Aucune note de frais valable ne rembourse plus cette facture (note rejetée ou supprimée) : remets-la en traitement.'}
      </p>
      {editor && <ActionButton href={urls.reopen}>Remettre en traitement</ActionButton>}
    </>
  )
}

const WAITING: Partial<Record<Settled, { text: string; undo: string }>> = {
  bank: { text: 'Comptabilisée et déjà réglée par la banque : elle attend la ligne du relevé, hors de « À payer ».', undo: 'Remettre dans « À payer »' },
  direct_debit: { text: 'Comptabilisée et domiciliée : la banque la prélève, pas de virement à faire.', undo: 'Payer par virement' },
  offset: { text: 'Comptabilisée et réglée par compensation : hors « À payer », la dette attend son écriture de compensation.', undo: 'Remettre dans « À payer »' },
}

function ToPay({ sheet }: { sheet: InvoiceSheet }) {
  const { invoice, transfer, unpost, alerts, editor, urls } = sheet
  const waiting = invoice.settled && WAITING[invoice.settled.via]
  return (
    <>
      <p className="ui-body">
        {invoice.creditNote
          ? `Comptabilisée. Le fournisseur nous doit encore ${formatCents(invoice.remainingCents)} : son virement se rapproche depuis « À affecter ».`
          : (waiting?.text ?? 'Prête à payer : elle est dans la file « À payer ».')}
      </p>
      {editor && waiting && <ActionButton href={urls.unsettle}>{waiting.undo}</ActionButton>}
      {editor && transfer && !invoice.settled && (
        <Disclosure summary="Pas de virement à faire ?">
          <DeclareSettlement url={urls.declareSettlement} dueOn={transfer.dueOn} />
        </Disclosure>
      )}
      {editor && unpost && !unpost.refusal && (
        <Disclosure summary="Défaire la passation" open={alerts.duplicates.length > 0}>
          <Unpost url={urls.unpost} duplicate={alerts.duplicates[0]?.id} />
        </Disclosure>
      )}
      {editor && unpost?.refusal && <p className="ui-hint">{unpost.refusal}</p>}
    </>
  )
}

const DECLARATIONS = [
  { value: 'direct_debit', label: 'Domiciliation', hint: 'La banque la prélèvera : hors fichier SEPA, toujours attendue en trésorerie.' },
  { value: 'bank', label: 'Déjà réglée par la banque', hint: 'Carte ou virement déjà fait : elle sort de « À payer ».' },
  { value: 'offset', label: 'Réglée par compensation', hint: 'Éteinte avec d’autres dettes, sans argent : hors « À payer » et trésorerie.' },
]

function DeclareSettlement({ url, dueOn }: { url: string; dueOn: string }) {
  const [via, setVia] = useState('direct_debit')
  const [reason, setReason] = useState('')
  const [settledOn, setSettledOn] = useState(dueOn)
  const [sending, setSending] = useState(false)
  const submit = (event: FormEvent) => {
    event.preventDefault()
    setSending(true)
    sendVisit('post', url, { settled_via: via, settled_on: settledOn, ...(via === 'offset' ? { reason } : {}) })
      .catch(() => {})
      .finally(() => setSending(false))
  }
  return (
    <form className="ui-form" onSubmit={submit}>
      <ChoiceField label="Comment elle est réglée" options={DECLARATIONS} value={via} hint={DECLARATIONS.find((option) => option.value === via)?.hint} onChange={setVia} />
      {via === 'offset' && (
        <TextField label="Précision, pour la comptable" value={reason} placeholder="Compensée avec les dettes de la SRL envers la SSI" onChange={(event) => setReason(event.target.value)} />
      )}
      <DateField label="Prélevée ou réglée le" value={settledOn} onChange={(event) => setSettledOn(event.target.value)} />
      <div className="ui-form-act">
        <Button type="submit" loading={sending}>
          Enregistrer
        </Button>
      </div>
    </form>
  )
}

// Un doublon, une facture qui n'est pas pour nous, une erreur à corriger :
// l'écriture est contre-passée, et le motif reste.
function Unpost({ url, duplicate }: { url: string; duplicate?: number }) {
  const [reason, setReason] = useState(duplicate ? `Doublon de la facture #${duplicate}` : '')
  const ready = reason.trim() !== ''
  const confirm = (title: string, confirmLabel: string) => ({ title, text: 'L’écriture d’achat est contre-passée : les deux restent au grand livre.', confirmLabel })
  return (
    <div className="ui-form">
      <TextField label="Pourquoi ?" required value={reason} placeholder="Doublon de la facture #…" hint="L’écriture d’achat est contre-passée, les deux restent au grand livre." onChange={(event) => setReason(event.target.value)} />
      {ready && (
        <div className="ui-form-act">
          <ActionButton variant="danger" href={url} data={{ reason, outcome: 'disputed' }} confirm={confirm('Défaire et contester cette facture ?', 'Contester la facture')}>
            Contester (doublon, pas pour nous)
          </ActionButton>
          <ActionButton href={url} data={{ reason, outcome: 'to_process' }} confirm={confirm('Défaire et remettre en traitement ?', 'Remettre en traitement')}>
            Remettre en traitement
          </ActionButton>
        </div>
      )}
    </div>
  )
}

// Payée en magasin par un membre : la dépense passe par sa note de frais, qui
// porte la charge. L'envoyer AUSSI au paiement compterait l'achat deux fois.
export function PaidByMember({ member, url }: { member: NonNullable<InvoiceSheet['member']>; url: string }) {
  const [line, setLine] = useState('')
  const [human, setHuman] = useState('')
  return (
    <Card title="Déjà payée par un membre ?" sub="La dépense va sur sa note de frais, avec cette pièce : la note le rembourse et porte la charge.">
      <div className="ui-form">
        {member.lines.length > 0 && (
          <SearchableSelect label="Déjà sur une note de frais, au même montant" clearable options={member.lines} value={line} placeholder="Aucune : l’ajouter à sa note" onChange={setLine} />
        )}
        {!line && (
          <SearchableSelect
            label="Le membre qui a payé"
            clearable
            options={member.humans}
            value={human}
            placeholder="Chercher un membre…"
            hint="La dépense s’ajoute à sa note encore enregistrée, ou à une nouvelle."
            onChange={setHuman}
          />
        )}
        <div className="ui-form-act">
          <ActionButton href={url} data={line ? { expense_line_id: line } : { human_id: human }}>
            Payée par ce membre
          </ActionButton>
        </div>
      </div>
    </Card>
  )
}
