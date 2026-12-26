import { useEffect, useRef, useState, type FormEvent } from 'react'

import { centsToInput, formatCents, isUnreadable, toCents } from '../../utils/money'
import { sendVisit } from '../../utils/visits'
import { Button, DateField, FormActions, MoneyField, SearchableSelect, type SelectOption } from '../ui'

export type Margins = { member: number; target: number; minimum: number; comfort: number }

type Suggestion = { member_price: number | null; recommended_public_price: number | null }

// UN NOUVEAU PALIER DE PRIX. Le prix sourcier suit le prix d'achat : le calcul
// vit dans Rails (`Catalog::BuildPrice`), parce que la marge est datée et se
// règle dans les Tarifs. Il se propose tant qu'on n'a pas tapé dans le champ.
// Le prix public ne se remplit jamais tout seul : c'est une décision.
export function PriceForm({
  url,
  suggestUrl,
  suppliers,
  supplierId,
  today,
  margins,
  craft,
}: {
  url: string
  suggestUrl: string
  suppliers: SelectOption[]
  supplierId: string
  today: string
  margins: Margins
  craft: boolean
}) {
  const [data, setData] = useState({ active_from: today, purchase_price: '', member_price: '', public_price: '', third_party_id: supplierId })
  const [recommended, setRecommended] = useState<number | null>(null)
  const [busy, setBusy] = useState(false)
  const typedMember = useRef(false)
  const pending = useRef<AbortController | null>(null)
  const set = (change: Partial<typeof data>) => setData((before) => ({ ...before, ...change }))
  useEffect(() => () => pending.current?.abort(), [])

  // Une frappe rapide lance plusieurs demandes : seule la dernière compte.
  const suggest = async (purchase: string, on: string) => {
    pending.current?.abort()
    const cents = toCents(purchase)
    if (cents === null) {
      setRecommended(null)
      if (!typedMember.current) set({ member_price: '' })
      return
    }
    const request = new AbortController()
    pending.current = request
    try {
      const query = new URLSearchParams({ purchase: centsToInput(cents), on })
      const response = await fetch(`${suggestUrl}&${query}`, { signal: request.signal, headers: { Accept: 'application/json' } })
      if (!response.ok) return
      const found: Suggestion = await response.json()
      setRecommended(found.recommended_public_price)
      if (!typedMember.current && found.member_price !== null) set({ member_price: centsToInput(Math.round(found.member_price * 100)) })
    } catch {
      // Remplacée par une frappe plus récente, ou connexion coupée : le champ
      // sourcier laissé vide se calcule de toute façon à l'enregistrement.
    }
  }

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    const prices = [data.purchase_price, data.member_price, data.public_price]
    if (busy || prices.some(isUnreadable)) return
    setBusy(true)
    const [purchase_price, member_price, public_price] = prices.map((text) => centsToInput(toCents(text)))
    try {
      await sendVisit('post', url, { catalog_price: { ...data, purchase_price, member_price, public_price } })
      typedMember.current = false
      setRecommended(null)
      set({ purchase_price: '', member_price: '', public_price: '' })
    } catch {
      // Refusé : la saisie reste là, `Flash` dit pourquoi.
    } finally {
      setBusy(false)
    }
  }

  return (
    <form className="ui-form" onSubmit={submit} noValidate>
      <div className="ui-cat-new">
        <DateField
          label="À partir du"
          required
          value={data.active_from}
          onChange={(event) => {
            set({ active_from: event.target.value })
            suggest(data.purchase_price, event.target.value)
          }}
        />
        <MoneyField
          label="Achat"
          value={data.purchase_price}
          placeholder="0,00"
          onChange={(event) => {
            set({ purchase_price: event.target.value })
            suggest(event.target.value, data.active_from)
          }}
        />
        <MoneyField
          label="Sourcier"
          value={data.member_price}
          placeholder="Calculé"
          onChange={(event) => {
            typedMember.current = event.target.value !== ''
            set({ member_price: event.target.value })
          }}
        />
        <MoneyField
          label="Public"
          value={data.public_price}
          placeholder="0,00"
          hint={!craft && recommended !== null ? `Conseillé : ${formatCents(Math.round(recommended * 100))}` : undefined}
          onChange={(event) => set({ public_price: event.target.value })}
        />
      </div>
      <SearchableSelect
        label="Fournisseur"
        clearable
        options={suppliers}
        value={data.third_party_id}
        placeholder="Aucun"
        onChange={(third_party_id) => set({ third_party_id })}
      />
      <p className="ui-hint">
        {craft
          ? 'Pour un article d’artisanat, c’est l’artisan qui fixe son prix de vente : pose-le en prix public, sans marge. La part des 4 Sources est la commission de sa fiche.'
          : `Le prix sourcier suit le prix d’achat, avec ${margins.member} % de marge. Le prix public conseillé vise ${margins.target} % : la marge s’affiche en rouge sous ${margins.minimum} %, en orange jusqu’à ${margins.comfort} %, en vert au-delà.`}{' '}
        Un palier posé à la même date qu’un autre le corrige.
      </p>
      <FormActions>
        <Button type="submit" variant="primary" loading={busy}>
          Ajouter le palier
        </Button>
      </FormActions>
    </form>
  )
}
