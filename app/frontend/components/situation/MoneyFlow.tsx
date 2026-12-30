// Où part ce que paie un client : une barre, quatre parts (frais, personne qui
// travaille, TVA de la SRL, 4 Sources). « Sans la TVA », sa part glisse dans
// celle des 4 Sources : on voit ce qu'elle prend. Couleurs vérifiées pour les
// daltoniens, dans cet ordre ; chaque part assez large porte son montant, et le
// survol comme le tableau à côté donnent les autres.
import { formatCents, formatEuros } from '../../utils/money'

export type Amounts = { revenueCents: number; costsCents: number; feeCents: number; vatCents: number; beforeCents: number; afterCents: number }

const PARTS = [
  { key: 'costs', label: 'Frais' },
  { key: 'fee', label: 'Personnes qui travaillent' },
  { key: 'vat', label: 'TVA de la SRL' },
  { key: 'house', label: 'Les 4 Sources' },
] as const

export function FlowLegend() {
  return (
    <ul className="vc-legend">
      {PARTS.map(({ key, label }) => (
        <li key={key}>
          <span className={`ui-swatch vc-${key}`} aria-hidden="true" />
          {label}
        </li>
      ))}
    </ul>
  )
}

// `max` : l'échelle commune à plusieurs barres. Sans lui, la barre prend toute
// la largeur.
export function MoneyFlow({ label, amounts, withVat, max, exact = false }: { label: string; amounts: Amounts; withVat: boolean; max?: number; exact?: boolean }) {
  const values = {
    costs: amounts.costsCents,
    fee: amounts.feeCents,
    vat: withVat ? amounts.vatCents : 0,
    house: withVat ? amounts.afterCents : amounts.beforeCents,
  }
  const drawn = PARTS.map((part) => ({ ...part, cents: values[part.key], width: Math.max(values[part.key], 0) }))
  const total = drawn.reduce((sum, part) => sum + part.width, 0)
  const scale = Math.max(max ?? total, 1)
  const spoken = drawn.filter((part) => part.cents !== 0).map((part) => `${part.label} ${formatCents(part.cents)}`)
  return (
    <div className="vc-flow" role="img" aria-label={`${label} : ${spoken.join(', ')}`}>
      {drawn.map((part) => (
        <i key={part.key} className={`vc-${part.key}`} style={{ width: `${(part.width * 100) / scale}%` }} title={`${part.label} : ${formatCents(part.cents)}`}>
          {part.width / scale > 0.066 && <span>{exact ? formatCents(part.cents) : formatEuros(part.cents)}</span>}
        </i>
      ))}
    </div>
  )
}
