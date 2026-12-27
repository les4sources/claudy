import { router } from '@inertiajs/react'
import { useState, type FormEvent, type ReactNode } from 'react'

import { Button } from '../ui'

// Les filtres d'une liste à plusieurs critères, envoyés ensemble par un bouton
// (chercher dix mille lignes à chaque lettre serait lent). Tout passe par
// l'ADRESSE : la vue filtrée se partage, Retour la retrouve. `values` porte les
// noms des paramètres Rails ; ce que l'adresse porte d'autre (`kind`) est gardé.
export function FilterForm({
  values,
  label,
  submitLabel = 'Filtrer',
  compact = false,
  children,
}: {
  values: Record<string, string>
  label: string
  submitLabel?: string
  // Deux ou trois champs seulement (une période) : à leur largeur, à gauche.
  compact?: boolean
  children: (draft: Record<string, string>, set: (name: string) => (value: string) => void) => ReactNode
}) {
  const [draft, setDraft] = useState(values)
  const set = (name: string) => (value: string) => setDraft((before) => ({ ...before, [name]: value }))

  const submit = (event: FormEvent) => {
    event.preventDefault()
    const query = new URLSearchParams(window.location.search)
    Object.entries(draft).forEach(([name, value]) => (value.trim() ? query.set(name, value.trim()) : query.delete(name)))
    query.delete('page')
    router.visit(`${window.location.pathname}${query.size ? `?${query}` : ''}`, { preserveScroll: true, preserveState: true })
  }

  return (
    <form className={`ui-bk-filters${compact ? ' is-compact' : ''}`} role="search" aria-label={label} onSubmit={submit}>
      {children(draft, set)}
      <Button type="submit">{submitLabel}</Button>
    </form>
  )
}
