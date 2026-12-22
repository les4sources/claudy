import type { StatusKind } from '../../components/ui'

// Les cinq états d'une prestation (`Reports::CarrierYear::STATES`), du plus
// avancé au moins avancé, avec leur forme de statut et leur couleur de barre.
export type ItemState = 'paid' | 'issued' | 'draft' | 'pending' | 'to_confirm'

export const STATE_META: Record<ItemState, { kind: StatusKind; label: string; color: string }> = {
  paid: { kind: 'ok', label: 'Payé', color: 'var(--ui-green)' },
  issued: { kind: 'pre', label: 'Émis, à payer', color: 'var(--ui-blue-ink)' },
  draft: { kind: 'wait', label: 'Brouillon', color: 'var(--ui-blue-mid)' },
  pending: { kind: 'todo', label: 'Pas encore relevé', color: 'var(--ui-yellow)' },
  to_confirm: { kind: 'wait', label: 'Tenue à confirmer', color: 'var(--ui-line)' },
}

const whole = new Intl.NumberFormat('fr-BE', { style: 'currency', currency: 'EUR', maximumFractionDigits: 0 })
const cents = new Intl.NumberFormat('fr-BE', { style: 'currency', currency: 'EUR', minimumFractionDigits: 2 })

// « 680 € », « 82,50 € » : les centimes seulement quand il y en a.
export function euros(amountCents: number): string {
  return (amountCents % 100 === 0 ? whole : cents).format(amountCents / 100)
}
