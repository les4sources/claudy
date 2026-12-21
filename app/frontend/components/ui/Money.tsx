import { formatCents } from '../../utils/money'

// Un montant en euros, chiffres alignés (« 1 234,50 € »). `signed` montre le
// sens (+ / −) et le colore : entrée en vert, sortie en rouge. Zéro reste
// discret. Les totaux d'une colonne s'alignent à droite (`Table` align right).
export function Money({ cents, signed = false, strong = false }: { cents: number; signed?: boolean; strong?: boolean }) {
  const tone = cents === 0 ? 'zero' : signed ? (cents > 0 ? 'in' : 'out') : 'plain'
  const text = signed && cents > 0 ? `+${formatCents(cents)}` : formatCents(cents)
  return <span className={`ui-money-v is-${tone}${strong ? ' is-strong' : ''}`}>{text}</span>
}
