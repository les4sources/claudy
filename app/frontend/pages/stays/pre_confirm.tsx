// Pré-confirmer une demande : décider de l'acompte, le client reçoit le lien
// pour le payer. Rendu par `StaysController#pre_confirm` (`Stays::DecisionProps`).
import { useForm } from '@inertiajs/react'

import { Decision, type DecisionStay, type DecisionUrls } from '../../components/stays/Decision'
import { priceParam } from '../../components/settings/fields'
import { MoneyField } from '../../components/ui'
import { centsToInput, isUnreadable, toCents, UNREADABLE_AMOUNT } from '../../utils/money'

export type Props = { stay: DecisionStay; suggestedCents: number | null; ratePercent: number; urls: DecisionUrls }

export default function PreConfirm({ stay, suggestedCents, ratePercent, urls }: Props) {
  const form = useForm({ depositAmount: centsToInput(suggestedCents) })
  const amount = form.data.depositAmount
  const cents = toCents(amount)
  const send = () => {
    if (!cents || cents < 0) return form.setError('depositAmount', isUnreadable(amount) ? UNREADABLE_AMOUNT : 'Écris l’acompte à demander, plus grand que 0.')
    form.transform((data) => ({ deposit_amount: priceParam(data.depositAmount) }) as never)
    form.post(urls.submit)
  }
  const share = cents && stay.totalCents > 0 ? ` Soit ${Math.round((100 * cents) / stay.totalCents)} % du total.` : ''

  return (
    <Decision
      title="Pré-confirmer le séjour"
      phrase="Le client reçoit le montant de l’acompte et le lien pour le payer. Son paiement confirme le séjour."
      stay={stay}
      urls={urls}
      submitLabel="Pré-confirmer et demander l’acompte"
      sending={form.processing}
      onSubmit={send}
    >
      <MoneyField
        label="Acompte à demander"
        hint={(suggestedCents ? `Proposé : ${ratePercent} % du séjour, hors activités. Change-le comme tu veux.` : 'Rien à proposer pour ce séjour : écris le montant.') + share}
        value={amount}
        error={form.errors.depositAmount}
        onChange={({ target }) => {
          form.setData('depositAmount', target.value)
          form.clearErrors()
        }}
      />
    </Decision>
  )
}
