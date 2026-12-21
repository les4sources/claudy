import type { VisitOptions } from '@inertiajs/core'
import { Link, router } from '@inertiajs/react'
import { useEffect, useRef, useState, type ReactNode } from 'react'

import { Icon } from './Icon'

// Barre de FILTRES d'une liste : recherche, pastilles, dates. Tout vit dans
// l'ADRESSE (`?q=…&statut=…`) : on partage une liste filtrée, Précédent y
// revient, Rails filtre. Sous la barre, les filtres actifs, chacun avec sa
// croix, et « Tout effacer ».
// Remplace `auto-submit`, `shared/_search_field` et `finance/shared/entity_filter`.
export function FilterBar({ children, label = 'Filtres' }: { children: ReactNode; label?: string }) {
  return (
    <div className="ui-filters" role="search" aria-label={label}>
      {children}
    </div>
  )
}

// Change UN paramètre de l'adresse et recharge la liste (sans `page`, qui
// repart de 1). Valeur vide = paramètre retiré.
export function visitWithParam(name: string, value: string, options: VisitOptions = {}) {
  const params = new URLSearchParams(window.location.search)
  if (value) params.set(name, value)
  else params.delete(name)
  params.delete('page')
  const query = params.toString()
  router.get(`${window.location.pathname}${query ? `?${query}` : ''}`, {}, { preserveState: true, preserveScroll: true, replace: true, ...options })
}

// Recherche libre : sans casse ni accents côté Rails, envoyée 350 ms après
// la dernière lettre (et tout de suite à Entrée). La réponse à une recherche ne
// réécrit jamais le champ : on a pu continuer à taper entre-temps. Seul un
// changement venu d'ailleurs (« Tout effacer », Retour) le fait.
export function SearchFilter({
  value,
  name = 'q',
  label = 'Chercher',
  placeholder = 'Chercher…',
}: {
  value: string
  name?: string
  label?: string
  placeholder?: string
}) {
  const [text, setText] = useState(value)
  const input = useRef<HTMLInputElement>(null)
  const timer = useRef<number | undefined>(undefined)
  // La dernière recherche partie (ou affichée), pour reconnaître sa réponse.
  const sent = useRef(value)
  useEffect(() => {
    if (value === sent.current) return
    sent.current = value
    // En pleine frappe, le texte de la personne gagne : il part dans un instant.
    if (timer.current !== undefined && document.activeElement === input.current) return
    window.clearTimeout(timer.current)
    timer.current = undefined
    setText(value)
  }, [value])
  useEffect(() => () => window.clearTimeout(timer.current), [])

  const send = (next: string) => {
    window.clearTimeout(timer.current)
    timer.current = undefined
    const query = next.trim()
    if (query === sent.current) return
    sent.current = query
    visitWithParam(name, query, {
      // Jamais arrivée : Entrée doit pouvoir la relancer.
      onNetworkError: () => {
        if (sent.current === query) sent.current = value
      },
    })
  }

  return (
    <label className="ui-search">
      <Icon name="search" size={16} />
      <span className="ui-sr">{label}</span>
      <input
        ref={input}
        type="search"
        className="ui-input"
        placeholder={placeholder}
        value={text}
        onChange={(event) => {
          const next = event.target.value
          setText(next)
          window.clearTimeout(timer.current)
          timer.current = window.setTimeout(() => send(next), 350)
        }}
        onKeyDown={(event) => {
          if (event.key === 'Enter') {
            event.preventDefault()
            send(text)
          }
        }}
      />
    </label>
  )
}

export type Chip = { label: string; href: string; on?: boolean; count?: number }

// Pastilles à cocher : plusieurs choix à la fois (« Gîte », « Chambres »,
// « Camping »). Pour UN choix parmi plusieurs, c'est `Segmented`.
export function ChipFilter({ label, chips }: { label: string; chips: Chip[] }) {
  return (
    <div className="ui-chips" role="group" aria-label={label}>
      {chips.map((chip) => (
        <Link key={chip.href} href={chip.href} className="ui-chip" aria-pressed={chip.on ? 'true' : 'false'} preserveState preserveScroll>
          {chip.on && <Icon name="check" size={14} />}
          {chip.label}
          {chip.count !== undefined && <span className="ui-seg-n">{chip.count}</span>}
        </Link>
      ))}
    </div>
  )
}

export type ActiveFilter = { label: string; removeHref: string }

export function ActiveFilters({ filters, clearHref, count }: { filters: ActiveFilter[]; clearHref: string; count?: string }) {
  if (filters.length === 0) return count ? <p className="ui-afilters-c">{count}</p> : null
  return (
    <div className="ui-afilters">
      {count && <span className="ui-afilters-c">{count}</span>}
      <ul aria-label="Filtres actifs">
        {filters.map((filter) => (
          <li key={filter.removeHref}>
            <Link className="ui-afilter" href={filter.removeHref} preserveState preserveScroll aria-label={`Retirer le filtre ${filter.label}`}>
              {filter.label}
              <Icon name="x" size={14} />
            </Link>
          </li>
        ))}
      </ul>
      <Link className="ui-card-link" href={clearHref} preserveState preserveScroll>
        Tout effacer
      </Link>
    </div>
  )
}
