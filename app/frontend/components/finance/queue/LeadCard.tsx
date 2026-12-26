import type { VisitOptions } from '@inertiajs/core'
import { router } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { centsToInput, formatCents, isUnreadable, toCents } from '../../../utils/money'
import { keep } from '../../../utils/visits'
import { ActionButton, Button, MoneyField, SearchableSelect, type SelectOption } from '../../ui'
import type { Lead } from './types'

type Visit = Omit<VisitOptions, 'method' | 'data'>

// Une piste de rapprochement : ce qu'elle est, pourquoi on la propose, et le
// bouton qui la confirme. Le détail d'un séjour montre où ira chaque euro.
export function LeadCard({ lead, flows, visit }: { lead: Lead; flows: SelectOption[]; visit?: Visit }) {
  return (
    <div className="ui-bk-lead">
      <div className="ui-bk-grow">
        <p className="ui-body">
          <strong>{lead.title}</strong>
          {lead.text && `, ${lead.text}`}
        </p>
        {lead.reason && <p className="ui-hint">{lead.reason}</p>}
        {lead.lines.length > 0 && (
          <ul className="ui-bk-tasks">
            {lead.lines.map((line, index) => (
              <li key={index}>
                {line.label} : <strong>{formatCents(line.amountCents)}</strong>
                {line.team && ` · ${line.team}`}
              </li>
            ))}
          </ul>
        )}
        {lead.see && (
          <a className="ui-card-link" href={lead.see.url}>
            {lead.see.label}
          </a>
        )}
      </div>
      {lead.note && <p className="ui-hint">{lead.note}</p>}
      {lead.action &&
        (lead.settle ? (
          <SettleForm action={lead.action} settle={lead.settle} flows={flows} visit={visit} />
        ) : (
          <ActionButton small variant="primary" href={lead.action.url} visit={visit}>
            {lead.action.label}
          </ActionButton>
        ))}
    </div>
  )
}

// Le règlement d'un habitant : le POSTE se choisit ici, avant d'enregistrer.
// On ne baisse le montant que pour un virement qui paie deux choses.
function SettleForm({ action, settle, flows, visit }: { action: { label: string; url: string }; settle: { flow: string; amountCents: number }; flows: SelectOption[]; visit?: Visit }) {
  const [flow, setFlow] = useState(settle.flow)
  const [amount, setAmount] = useState(centsToInput(settle.amountCents))
  const [sending, setSending] = useState(false)

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (sending || isUnreadable(amount)) return
    router.post(
      action.url,
      { flow, amount: centsToInput(toCents(amount)) },
      { ...keep, ...visit, onStart: () => setSending(true), onFinish: () => setSending(false) },
    )
  }

  return (
    <form className="ui-bk-settle" onSubmit={submit}>
      <SearchableSelect label="Poste réglé" required options={flows} value={flow} onChange={setFlow} />
      <MoneyField label="Montant imputé" required value={amount} onChange={(event) => setAmount(event.target.value)} />
      <Button small type="submit" variant="primary" loading={sending}>
        {action.label}
      </Button>
    </form>
  )
}
