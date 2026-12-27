import { formatCents, formatEuros } from '../../utils/money'

// Un montant en euros, chiffres alignés (« 1 234,50 € »). `signed` montre le
// sens (+ / −) et le colore : entrée en vert, sortie en rouge. Zéro reste
// discret. Les totaux d'une colonne s'alignent à droite (`Table` align right).
// `whole` : à l'euro près, quand les centimes n'apprennent rien (un budget).
export function Money({ cents, signed = false, strong = false, whole = false }: { cents: number; signed?: boolean; strong?: boolean; whole?: boolean }) {
  const tone = cents === 0 ? 'zero' : signed ? (cents > 0 ? 'in' : 'out') : 'plain'
  const amount = whole ? formatEuros(cents) : formatCents(cents)
  const text = signed && cents > 0 ? `+${amount}` : amount
  return <span className={`ui-money-v is-${tone}${strong ? ' is-strong' : ''}`}>{text}</span>
}
