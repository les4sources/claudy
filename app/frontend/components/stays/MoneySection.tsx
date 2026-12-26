// PAIEMENT : le total, la part encaissée, chaque paiement, ce qui reste à
// percevoir. Le solde porte sur l'exigible (Rails) : une activité à valider
// n'est pas due.
import { useState } from 'react'

import { centsToInput, toCents } from '../../utils/money'
import { DateField, Icon, MoneyField, SearchableSelect, Status, TextField, type SelectOption } from '../ui'
import { Act, ActForm, Reveal, Section } from './parts'
import type { Money, Payment } from './types'

const PAYMENT_STATES: SelectOption[] = [
  { value: 'paid', label: 'Encaissé' },
  { value: 'pending', label: 'En attente' },
]

// « 12,50 » tel qu'on le tape, en nombre pour Rails ; illisible, on l'envoie
// tel quel et c'est lui qui le dit.
const amountOf = (text: string) => {
  const cents = toCents(text)
  return cents === null ? text : String(cents / 100)
}

export function MoneySection({ money }: { money: Money }) {
  return (
    <Section
      title="Paiement"
      meta={
        !money.due && (
          <p className="ui-sd-ok">
            <Icon name="check" size={16} />
            Tout est en ordre
          </p>
        )
      }
    >
      <dl className="ui-sd-money">
        <div>
          <dt>Total du séjour</dt>
          <dd>{money.total}</dd>
        </div>
        {money.waiting && (
          <div className="is-muted">
            <dt>Activités à valider</dt>
            <dd>{money.waiting}</dd>
          </div>
        )}
      </dl>
      {money.progress !== null && (
        <div className={`ui-sd-gauge${money.due ? '' : ' is-done'}`} role="img" aria-label={`${money.progress} % encaissé`}>
          <i style={{ width: `${money.progress}%` }} />
        </div>
      )}
      {money.payments.length > 0 && (
        <ul className="ui-sd-payments">
          {money.payments.map((payment) => (
            <PaymentLine key={payment.id} payment={payment} />
          ))}
        </ul>
      )}
      {money.due && (
        <div className="ui-sd-due">
          <span>Solde à percevoir</span>
          <b>{money.due}</b>
        </div>
      )}
      {/* Ouvert d'office quand rien n'est encore encaissé : c'est le geste attendu. */}
      <Reveal label="Enregistrer un paiement" open={Boolean(money.due) && money.payments.length === 0}>
        {(close) => <NewPayment money={money} onDone={close} />}
      </Reveal>
      {money.voucher && (
        <Reveal label="Payer avec un bon cadeau" icon="gift">
          {(close) => <VoucherForm voucher={money.voucher!} onDone={close} />}
        </Reveal>
      )}
    </Section>
  )
}

function PaymentLine({ payment }: { payment: Payment }) {
  const [open, setOpen] = useState(false)
  const { edit, source } = payment
  const row = (
    <>
      <span className="ui-pay-m">
        <b>{payment.method}</b>
        <span className="ui-pay-s">
          {payment.status && <Status {...payment.status} />}
          <span title={payment.dateTitle ?? undefined}>{payment.date}</span>
        </span>
      </span>
      <span className={`ui-pay-a${payment.refunded ? ' is-off' : ''}`}>{payment.amount}</span>
    </>
  )
  if (!edit) {
    return (
      <li className="ui-pay">
        <div className="ui-pay-row">{row}</div>
        {source && (
          <div className="ui-pay-from">
            {source.text && <span>{source.text}</span>}
            {source.link && (
              <a className="ui-sd-link" href={source.link.url} {...(source.external && { target: '_blank', rel: 'noopener' })}>
                {source.link.label}
              </a>
            )}
            {source.cancel && (
              <Act
                url={source.cancel.url}
                method="delete"
                variant="ghost"
                confirm={{
                  title: `Annuler l’utilisation du bon ${source.cancel.code} ?`,
                  text: `${payment.amount} reviennent sur le bon.`,
                  confirmLabel: 'Annuler l’utilisation',
                  danger: true,
                }}
              >
                Annuler l’utilisation
              </Act>
            )}
          </div>
        )}
      </li>
    )
  }
  return (
    <li className="ui-pay">
      <details open={open} onToggle={(event) => setOpen(event.currentTarget.open)}>
        <summary className="ui-pay-row">
          {row}
          <span className="ui-pay-c">
            <Icon name="up" size={18} />
          </span>
          <span className="ui-sr">Modifier ce paiement</span>
        </summary>
        {open && (
          <div className="ui-pay-edit">
            <EditPayment edit={edit} onDone={() => setOpen(false)} />
            <div className="ui-pay-more">
              {!payment.pending && (
                <Act url={edit.url} data={{ payment: { status: 'pending' } }} variant="ghost">
                  Repasser en attente
                </Act>
              )}
              {edit.deletable && (
                <Act
                  url={edit.url}
                  method="delete"
                  icon="trash"
                  variant="ghost"
                  confirm={{
                    title: 'Supprimer ce paiement ?',
                    text: `${payment.method ?? 'Paiement'} de ${payment.amount}. Le solde du séjour sera recalculé.`,
                    confirmLabel: 'Supprimer le paiement',
                    danger: true,
                  }}
                >
                  Supprimer
                </Act>
              )}
            </div>
          </div>
        )}
      </details>
      {/* Le geste attendu sur un paiement en attente reste visible, ligne fermée. */}
      {payment.pending && (
        <div className="ui-pay-from">
          <Act url={edit.url} data={{ payment: { status: 'paid' } }} icon="check">
            Marquer payé
          </Act>
        </div>
      )}
    </li>
  )
}

function EditPayment({ edit, onDone }: { edit: NonNullable<Payment['edit']>; onDone: () => void }) {
  const [amount, setAmount] = useState(centsToInput(edit.amountCents))
  const [paidOn, setPaidOn] = useState(edit.paidOn ?? '')
  const [method, setMethod] = useState(edit.method)
  return (
    <ActForm
      url={edit.url}
      method="patch"
      className="ui-pay-form"
      data={() => ({ payment: { amount: amountOf(amount), paid_on: paidOn, payment_method: method } })}
      submit="Enregistrer"
      onDone={onDone}
    >
      <MoneyField label="Montant" required value={amount} onChange={(event) => setAmount(event.target.value)} />
      <DateField label="Date du paiement (facultatif)" value={paidOn} onChange={(event) => setPaidOn(event.target.value)} />
      <div className="ui-pay-wide">
        <SearchableSelect label="Moyen" options={edit.methods} value={method} onChange={setMethod} placeholder="Chercher un moyen…" required />
      </div>
    </ActForm>
  )
}

function NewPayment({ money, onDone }: { money: Money; onDone: () => void }) {
  const [amount, setAmount] = useState('')
  const [paidOn, setPaidOn] = useState('')
  const [method, setMethod] = useState(money.defaultMethod)
  const [status, setStatus] = useState('paid')
  return (
    <ActForm
      url={money.url}
      data={() => ({ payment: { amount: amountOf(amount), paid_on: paidOn, payment_method: method, status } })}
      submit="Ajouter le paiement"
      onDone={onDone}
    >
      <MoneyField label="Montant" required value={amount} onChange={(event) => setAmount(event.target.value)} />
      <DateField label="Date du paiement (facultatif)" value={paidOn} onChange={(event) => setPaidOn(event.target.value)} />
      <SearchableSelect label="Moyen" options={money.methods} value={method} onChange={setMethod} placeholder="Chercher un moyen…" required />
      <SearchableSelect label="Statut" options={PAYMENT_STATES} value={status} onChange={setStatus} placeholder="Chercher un statut…" required />
    </ActForm>
  )
}

// Un bon ne paie ni les repas, ni le bar, ni les Pizza Party : Rails dit
// combien il peut payer ici.
function VoucherForm({ voucher, onDone }: { voucher: { max: string; url: string }; onDone: () => void }) {
  const [code, setCode] = useState('')
  const [amount, setAmount] = useState('')
  return (
    <ActForm url={voucher.url} data={() => ({ redemption: { code, amount } })} submit="Utiliser le bon" onDone={onDone}>
      <TextField
        label="Code du bon"
        required
        placeholder="4S-XXXX-XXXX"
        autoComplete="off"
        autoCapitalize="characters"
        spellCheck={false}
        value={code}
        onChange={(event) => setCode(event.target.value)}
      />
      <MoneyField
        label="Montant (facultatif)"
        hint={`Vide : tout ce que le bon peut payer ici, au plus ${voucher.max}. Hors repas, bar et Pizza Party.`}
        value={amount}
        onChange={(event) => setAmount(event.target.value)}
      />
    </ActForm>
  )
}
