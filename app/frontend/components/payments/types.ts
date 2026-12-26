import type { StatusOf } from '../stays/types'

// Un paiement, tel que `Payments::PageProps` (Ruby) l'envoie.
export type Payment = {
  id: string
  url: string
  // `null` : repris d'un ancien système qui ne la gardait pas.
  date: string | null
  dateNote: string | null
  method: string | null
  amountCents: number
  status: StatusOf | null
  source: {
    type: string
    name: string
    dates: string | null
    status: StatusOf | null
    // Un séjour s'ouvre en panneau.
    stay: boolean
    url: string | null
  }
}
