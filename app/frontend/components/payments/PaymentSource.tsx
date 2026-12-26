import { OPEN_STAY } from '../ui'
import type { Payment } from './types'

// Ce que le paiement règle, en lien quand on sait où l'ouvrir.
export function PaymentSource({ source }: { source: Payment['source'] }) {
  if (!source.url) return <>{source.name}</>
  return (
    <a href={source.url} {...(source.stay && OPEN_STAY)}>
      {source.name}
    </a>
  )
}
