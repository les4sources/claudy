// Le catalogue du bar et du cellier, tel que `Catalog::PageProps` (Ruby) l'envoie.

export type Margin = { percent: number; level: 'low' | 'medium' | 'good'; hint: string } | null

type Amounts = { purchaseCents: number | null; memberCents: number | null; publicCents: number | null; margin: Margin }

export type CatalogItem = Amounts & {
  id: number
  name: string
  category: string | null
  channel: string
  channelLabel: string
  consignorName: string | null
  active: boolean
  // « Depuis le 1 septembre 2026 » ; null sans palier en vigueur.
  period: string | null
  url: string
}

export type PriceTier = Amounts & {
  id: number
  period: string
  current: boolean
  note: string | null
  supplier: string | null
  referenceCents: number | null
  url: string
}
