import { useState, type FormEvent, type ReactNode } from 'react'

import { centsToInput, toCents, UNREADABLE_AMOUNT } from '../../utils/money'
import { sendVisit } from '../../utils/visits'
import { Button, ChoiceField, DateField, Dialog, MoneyField, SearchableSelect, TextField } from '../ui'
import type { EntryChoices } from './types'

type Props = { open: boolean; onClose: () => void; url: string; today: string; choices: EntryChoices }

// UN RÈGLEMENT REÇU : ce que le foyer a payé, le poste qu'il éteint, et où
// l'argent a atterri. Rails crée une seule écriture, en faveur du compte
// (`Finance::RecordSettlement`).
export function SettlementDialog({ code, ...props }: Props & { code: string }) {
  const { choices, today, url } = props
  const [data, setData] = useState({ amount: '', received_on: today, flow: 'charges', method: 'bank_transfer', received_channel: 'bank', reference: '' })
  const set = (change: Partial<typeof data>) => setData((before) => ({ ...before, ...change }))
  const reset = () => set({ amount: '', reference: '' })

  return (
    <EntryDialog
      {...props}
      title="Enregistrer un règlement"
      submitLabel="Enregistrer"
      amount={data.amount}
      check={(cents) => (cents <= 0 ? 'Un règlement est un montant positif.' : null)}
      send={(amount) => sendVisit('post', url, { settlement: { ...data, amount } }).then(reset)}
    >
      {(problem) => (
        <>
          <div className="ui-form-row">
            <MoneyField label="Montant" required value={data.amount} error={problem} data-autofocus onChange={(event) => set({ amount: event.target.value })} />
            <DateField label="Reçu le" required value={data.received_on} onChange={(event) => set({ received_on: event.target.value })} />
          </div>
          <SearchableSelect
            label="Poste réglé"
            required
            options={choices.flows}
            value={data.flow}
            onChange={(flow) => set({ flow })}
            hint="Le règlement éteint ce poste, des lignes les plus anciennes aux plus récentes."
          />
          <ChoiceField label="Moyen" options={choices.methods} value={data.method} onChange={(method) => set({ method })} />
          <ChoiceField
            label="Reçu où"
            options={choices.channels}
            value={data.received_channel}
            onChange={(received_channel) => set({ received_channel })}
            hint="L’endroit où l’argent a atterri, pas forcément le compte réglé."
          />
          <TextField label="Communication" value={data.reference} placeholder={code} onChange={(event) => set({ reference: event.target.value })} />
        </>
      )}
    </EntryDialog>
  )
}

// UNE ÉCRITURE à la main : positif, c'est dû par le compte ; négatif, en sa faveur.
export function EntryFormDialog(props: Props) {
  const { choices, today, url } = props
  const [data, setData] = useState({ amount: '', entry_date: today, label: '', flow: '' })
  const set = (change: Partial<typeof data>) => setData((before) => ({ ...before, ...change }))

  return (
    <EntryDialog
      {...props}
      title="Ajouter une écriture"
      submitLabel="Ajouter"
      amount={data.amount}
      check={(cents) => (cents === 0 ? 'Une écriture ne peut pas être à zéro.' : null)}
      send={(amount) => sendVisit('post', url, { account_entry: { ...data, amount } }).then(() => set({ amount: '', label: '' }))}
    >
      {(problem) => (
        <>
          <TextField
            label="Libellé"
            value={data.label}
            placeholder="Bières du vendredi, régularisation…"
            data-autofocus
            onChange={(event) => set({ label: event.target.value })}
          />
          <div className="ui-form-row">
            <MoneyField
              label="Montant"
              required
              value={data.amount}
              error={problem}
              hint="Positif : dû par le compte. Négatif : en sa faveur."
              onChange={(event) => set({ amount: event.target.value })}
            />
            <DateField label="Date" required value={data.entry_date} onChange={(event) => set({ entry_date: event.target.value })} />
          </div>
          <SearchableSelect label="Poste (facultatif)" clearable options={choices.flows} value={data.flow} onChange={(flow) => set({ flow })} />
        </>
      )}
    </EntryDialog>
  )
}

// Ce que les deux formulaires partagent : lire le montant, envoyer, et rester
// ouverts si Rails refuse (`Flash` dit pourquoi).
function EntryDialog({
  open,
  onClose,
  title,
  submitLabel,
  amount,
  check,
  send,
  children,
}: Props & {
  title: string
  submitLabel: string
  amount: string
  check: (cents: number) => string | null
  send: (amount: string) => Promise<void>
  children: (problem: string | undefined) => ReactNode
}) {
  const [busy, setBusy] = useState(false)
  const [tried, setTried] = useState(false)
  const cents = toCents(amount)
  const problem = cents === null ? (amount.trim() === '' ? 'Écris le montant.' : UNREADABLE_AMOUNT) : check(cents)

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    setTried(true)
    if (busy || problem) return
    setBusy(true)
    try {
      await send(centsToInput(cents))
      setTried(false)
      onClose()
    } catch {
      // Refusé ou connexion coupée : la saisie reste là, `Flash` le dit.
    } finally {
      setBusy(false)
    }
  }

  return (
    <Dialog open={open} onClose={onClose} title={title}>
      <form className="ui-form" onSubmit={submit} noValidate>
        {children(tried && problem ? problem : undefined)}
        <div className="ui-form-act">
          <Button type="submit" variant="primary" loading={busy}>
            {submitLabel}
          </Button>
          <Button variant="ghost" onClick={onClose}>
            Annuler
          </Button>
        </div>
      </form>
    </Dialog>
  )
}
